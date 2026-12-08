library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity axis_async_frame_fifo is
    generic (
        DATA_WIDTH      : positive := 8;
        SLOT_BITS       : positive := 1;
        SLOT_ADDR_WIDTH : positive := 11;
        MAX_FRAME_BYTES : positive := 1514
    );
    port (
        -- wr domain
        s_axis_clk    : in  std_logic;
        s_axis_rst    : in  std_logic;

        s_axis_tdata  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;
        s_axis_tuser  : in  std_logic;
        s_axis_drop   : out std_logic;

        -- rd domain
        m_axis_clk    : in  std_logic;
        m_axis_rst    : in  std_logic;

        m_axis_tdata  : out std_logic_vector(DATA_WIDTH-1 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic;
        m_axis_tuser  : out std_logic
    );
end entity;

architecture rtl of axis_async_frame_fifo is

    constant SLOT_COUNT : positive := 2**SLOT_BITS;
    constant SLOT_SIZE  : positive := 2**SLOT_ADDR_WIDTH;
    constant DEPTH      : positive := SLOT_COUNT*SLOT_SIZE;

    subtype ptr_t is unsigned(SLOT_BITS downto 0);
    subtype word_t is std_logic_vector(DATA_WIDTH downto 0);

    type ram_t is array (0 to DEPTH-1) of word_t;
    signal ram : ram_t;

    -- Frame pointers
    signal wr_bin  : ptr_t;
    signal wr_gray : ptr_t;

    signal rd_bin  : ptr_t;
    signal rd_gray : ptr_t;

    -- Synchronized frame pointers
    signal rd_sync1 : ptr_t;
    signal rd_sync2 : ptr_t;

    signal wr_sync1 : ptr_t;
    signal wr_sync2 : ptr_t;

    -- Byte offsets within each frame slot
    signal wr_offset : natural range 0 to SLOT_SIZE-1;
    signal rd_offset : natural range 0 to SLOT_SIZE-1;

    signal fifo_full  : std_logic;
    signal fifo_empty : std_logic;
    signal dropping : std_logic;

    signal out_reg   : word_t;
    signal out_valid : std_logic;
    signal rd_fetch : std_logic;

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of rd_sync1 : signal is "TRUE";
    attribute ASYNC_REG of rd_sync2 : signal is "TRUE";
    attribute ASYNC_REG of wr_sync1 : signal is "TRUE";
    attribute ASYNC_REG of wr_sync2 : signal is "TRUE";

    function bin_to_gray(bin : ptr_t)
        return ptr_t is
    begin
        return bin xor shift_right(bin, 1);
    end function;

    function full_pointer(gray : ptr_t)
        return ptr_t is
        variable result : ptr_t;
    begin
        result := gray;
        result(SLOT_BITS downto SLOT_BITS-1) := not gray(SLOT_BITS downto SLOT_BITS-1);
        return result;
    end function;

    function ram_address(
        ptr    : ptr_t;
        offset : natural
    ) return natural is
    begin
        return to_integer(ptr(SLOT_BITS-1 downto 0)) * SLOT_SIZE + offset;
    end function;

begin

    assert MAX_FRAME_BYTES <= SLOT_SIZE
        report "Frame slot too small"
        severity failure;

    -- CDC from rd pointer to wr domain
    process(s_axis_clk)
    begin
        if rising_edge(s_axis_clk) then
            if s_axis_rst = '1' then
                rd_sync1 <= (others => '0');
                rd_sync2 <= (others => '0');
            else
                rd_sync1 <= rd_gray;
                rd_sync2 <= rd_sync1;
            end if;
        end if;
    end process;

    -- CDC from wr pointer to rd domain
    process(m_axis_clk)
    begin
        if rising_edge(m_axis_clk) then
            if m_axis_rst = '1' then
                wr_sync1 <= (others => '0');
                wr_sync2 <= (others => '0');
            else
                wr_sync1 <= wr_gray;
                wr_sync2 <= wr_sync1;
            end if;
        end if;
    end process;

    -- Full and empty detection
    fifo_full <= '1' when wr_gray = full_pointer(rd_sync2) else '0';
    fifo_empty <= '1' when rd_gray = wr_sync2 else '0';

    -- When full consume and discard the incoming frame.
    s_axis_tready <= not s_axis_rst;

    -- Write and frame commit logic
    process(s_axis_clk)
    begin
        if rising_edge(s_axis_clk) then
            if s_axis_rst = '1' then
                wr_bin      <= (others => '0');
                wr_gray     <= (others => '0');
                wr_offset   <= 0;
                dropping    <= '0';
                s_axis_drop <= '0';
            else
                s_axis_drop <= '0';
                if s_axis_tvalid = '1' then
                    if dropping = '1' or fifo_full = '1' or s_axis_tuser = '1' then
                        -- Discard the remainder of this frame
                        dropping <= '1';
                        if s_axis_tlast = '1' then
                            dropping    <= '0';
                            wr_offset   <= 0;
                            s_axis_drop <= '1';
                        end if;
                    else
                        ram(ram_address(wr_bin, wr_offset)) <= s_axis_tlast & s_axis_tdata;
                        if s_axis_tlast = '1' then
                            -- Commit complete valid frame
                            wr_bin    <= wr_bin + 1;
                            wr_gray   <= bin_to_gray(wr_bin + 1);
                            wr_offset <= 0;
                        elsif wr_offset = MAX_FRAME_BYTES-1 then
                            -- Frame exceeds maximum length
                            dropping <= '1';
                        else
                            wr_offset <= wr_offset + 1;
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process;

    -- Read control (nver fetch beyond the last byte of a frame)
    rd_fetch <= '1' when m_axis_rst = '0' and fifo_empty = '0' and (out_valid = '0' or (m_axis_tready = '1' and out_reg(DATA_WIDTH) = '0')) else '0';

    -- Synchronous RAM read
    process(m_axis_clk)
    begin
        if rising_edge(m_axis_clk) then
            if rd_fetch = '1' then
                out_reg <= ram(ram_address(rd_bin, rd_offset));
            end if;
        end if;
    end process;

    -- Read pointer and output validity
    process(m_axis_clk)
    begin
        if rising_edge(m_axis_clk) then
            if m_axis_rst = '1' then
                rd_bin    <= (others => '0');
                rd_gray   <= (others => '0');
                rd_offset <= 0;
                out_valid <= '0';
            else
                if rd_fetch = '1' then
                    out_valid <= '1';
                    if rd_offset < SLOT_SIZE-1 then
                        rd_offset <= rd_offset + 1;
                    end if;
                elsif out_valid = '1' and m_axis_tready = '1' then
                    out_valid <= '0';
                    if out_reg(DATA_WIDTH) = '1' then
                        -- Release frame slot only after the last byte is consumed
                        rd_bin    <= rd_bin + 1;
                        rd_gray   <= bin_to_gray(rd_bin + 1);
                        rd_offset <= 0;
                    end if;
                end if;
            end if;
        end if;
    end process;

    -- AXIS output
    m_axis_tdata <= out_reg(DATA_WIDTH-1 downto 0);
    m_axis_tlast <= out_reg(DATA_WIDTH);
    m_axis_tvalid <= out_valid and not m_axis_rst;
    -- Invalid frame never reach the output
    m_axis_tuser <= '0';

end architecture;


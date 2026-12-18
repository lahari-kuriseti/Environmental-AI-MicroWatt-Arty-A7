
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.wishbone_types.all;

entity flood_peripheral is
    port (
        clk    : in std_ulogic;
        rst    : in std_ulogic;
        wb_in  : in wb_io_master_out;
        wb_out : out wb_io_slave_out
    );
end entity flood_peripheral;

architecture Behavioral of flood_peripheral is

    -- Five 16-bit rainfall registers
    signal may_reg : unsigned(15 downto 0);
    signal jun_reg : unsigned(15 downto 0);
    signal jul_reg : unsigned(15 downto 0);
    signal aug_reg : unsigned(15 downto 0);
    signal sep_reg : unsigned(15 downto 0);

    -- AI classifier signals
    signal ai_start      : std_logic;
    signal ai_done       : std_logic;
    signal ai_prediction : std_logic_vector(1 downto 0);

    -- Status and result registers
    signal done_reg   : std_logic;
    signal busy_reg   : std_logic;
    signal result_reg : std_logic_vector(1 downto 0);

begin

    -- Existing Flood AI classifier
    flood_classifier : entity work.flood_ai
        port map (
            clk        => clk,
            rst        => rst,
            x0         => may_reg,
            x1         => jun_reg,
            x2         => jul_reg,
            x3         => aug_reg,
            x4         => sep_reg,
            start      => ai_start,
            prediction => ai_prediction,
            done       => ai_done
        );

    -- Wishbone register interface
    process(clk)
    begin
        if rising_edge(clk) then

            ai_start <= '0';

            wb_out.ack   <= '0';
            wb_out.stall <= '0';
            wb_out.dat   <= (others => '0');

            if rst = '1' then

                may_reg <= (others => '0');
                jun_reg <= (others => '0');
                jul_reg <= (others => '0');
                aug_reg <= (others => '0');
                sep_reg <= (others => '0');

                ai_start   <= '0';
                done_reg   <= '0';
                busy_reg   <= '0';
                result_reg <= (others => '0');

            else

                -- Capture AI prediction
                if ai_done = '1' then
                    result_reg <= ai_prediction;
                    done_reg   <= '1';
                    busy_reg   <= '0';
                end if;

                -- Valid Wishbone transaction
                if wb_in.cyc = '1' and
                   wb_in.stb = '1' then

                    wb_out.ack <= '1';

                    if wb_in.we = '1' then

                        -- Accept full-word writes
                        -- only when classifier is idle
                        if wb_in.sel = "1111" and
                           busy_reg = '0' then

                            case wb_in.adr(9 downto 0) is

                                when "0000000000" =>
                                    may_reg <= unsigned(
                                        wb_in.dat(15 downto 0));

                                when "0000000001" =>
                                    jun_reg <= unsigned(
                                        wb_in.dat(15 downto 0));

                                when "0000000010" =>
                                    jul_reg <= unsigned(
                                        wb_in.dat(15 downto 0));

                                when "0000000011" =>
                                    aug_reg <= unsigned(
                                        wb_in.dat(15 downto 0));

                                when "0000000100" =>
                                    sep_reg <= unsigned(
                                        wb_in.dat(15 downto 0));

                                when "0000000101" =>
                                    if wb_in.dat(0) = '1' then
                                        ai_start <= '1';
                                        done_reg <= '0';
                                        busy_reg <= '1';
                                    end if;

                                when others =>
                                    null;

                            end case;

                        end if;

                    else

                        -- Read registers
                        case wb_in.adr(9 downto 0) is

                            when "0000000000" =>
                                wb_out.dat(15 downto 0)
                                    <= std_logic_vector(may_reg);

                            when "0000000001" =>
                                wb_out.dat(15 downto 0)
                                    <= std_logic_vector(jun_reg);

                            when "0000000010" =>
                                wb_out.dat(15 downto 0)
                                    <= std_logic_vector(jul_reg);

                            when "0000000011" =>
                                wb_out.dat(15 downto 0)
                                    <= std_logic_vector(aug_reg);

                            when "0000000100" =>
                                wb_out.dat(15 downto 0)
                                    <= std_logic_vector(sep_reg);

                            when "0000000110" =>
                                wb_out.dat(0) <= done_reg;
                                wb_out.dat(1) <= busy_reg;

                            when "0000000111" =>
                                wb_out.dat(1 downto 0)
                                    <= result_reg;

                            when others =>
                                null;

                        end case;

                    end if;

                end if;

            end if;

        end if;
    end process;

end architecture Behavioral;

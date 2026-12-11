library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.wishbone_types.all;

entity pollution_peripheral is
    port (
        clk    : in std_ulogic;
        rst    : in std_ulogic;

        wb_in  : in wb_io_master_out;
        wb_out : out wb_io_slave_out
    );
end entity pollution_peripheral;

architecture Behavioral of pollution_peripheral is

    signal c6h6_reg : std_logic_vector(31 downto 0);
    signal nox_reg  : std_logic_vector(31 downto 0);
    signal no2_reg  : std_logic_vector(31 downto 0);
    signal s1_reg   : std_logic_vector(31 downto 0);
    signal s5_reg   : std_logic_vector(31 downto 0);

    signal ai_start  : std_logic;
    signal ai_done   : std_logic;
    signal ai_class  : std_logic;

    signal done_reg   : std_logic;
    signal result_reg : std_logic;
    signal busy_reg   : std_logic;

begin

    -- Existing Pollution AI classifier
    pollution_ai : entity work.pollution_decision_tree
        port map (
            clk       => clk,
            rst       => rst,
            start     => ai_start,

            c6h6_in   => c6h6_reg,
            nox_in    => nox_reg,
            no2_in    => no2_reg,
            s1_in     => s1_reg,
            s5_in     => s5_reg,

            class_out => ai_class,
            done      => ai_done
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

                c6h6_reg <= (others => '0');
                nox_reg  <= (others => '0');
                no2_reg  <= (others => '0');
                s1_reg   <= (others => '0');
                s5_reg   <= (others => '0');

                ai_start   <= '0';
                done_reg   <= '0';
                result_reg <= '0';
                busy_reg   <= '0';

            else

                -- Store classification result
                if ai_done = '1' then
                    result_reg <= ai_class;
                    done_reg   <= '1';
                    busy_reg   <= '0';
                end if;

                -- Valid Wishbone transaction
                if wb_in.cyc = '1' and
                   wb_in.stb = '1' then

                    wb_out.ack <= '1';

                    if wb_in.we = '1' then

                        -- Full 32-bit writes only
                        if wb_in.sel = "1111" and
                           busy_reg = '0' then

                            case wb_in.adr(9 downto 0) is

                                when "0000000000" =>
                                    c6h6_reg <= wb_in.dat;

                                when "0000000001" =>
                                    nox_reg <= wb_in.dat;

                                when "0000000010" =>
                                    no2_reg <= wb_in.dat;

                                when "0000000011" =>
                                    s1_reg <= wb_in.dat;

                                when "0000000100" =>
                                    s5_reg <= wb_in.dat;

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
                                wb_out.dat <= c6h6_reg;

                            when "0000000001" =>
                                wb_out.dat <= nox_reg;

                            when "0000000010" =>
                                wb_out.dat <= no2_reg;

                            when "0000000011" =>
                                wb_out.dat <= s1_reg;

                            when "0000000100" =>
                                wb_out.dat <= s5_reg;

                            when "0000000110" =>
                                wb_out.dat(0) <= done_reg;
                                wb_out.dat(1) <= busy_reg;

                            when "0000000111" =>
                                wb_out.dat(0) <= result_reg;

                            when others =>
                                null;

                        end case;

                    end if;

                end if;

            end if;

        end if;

    end process;

end architecture Behavioral;


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pollution_decision_tree is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        start     : in  std_logic;

        c6h6_in   : in  std_logic_vector(31 downto 0);
        nox_in    : in  std_logic_vector(31 downto 0);
        no2_in    : in  std_logic_vector(31 downto 0);
        s1_in     : in  std_logic_vector(31 downto 0);
        s5_in     : in  std_logic_vector(31 downto 0);

        class_out : out std_logic;
        done      : out std_logic
    );
end entity pollution_decision_tree;

architecture Behavioral of pollution_decision_tree is

    function classify (
        c6  : unsigned(31 downto 0);
        nx  : unsigned(31 downto 0);
        n2  : unsigned(31 downto 0);
        s1  : unsigned(31 downto 0);
        s5  : unsigned(31 downto 0)
    ) return std_logic is

    begin

        -- Root node: C6H6 <= 16.75
        if c6 <= to_unsigned(1675, 32) then

            -- Node 1: NOx <= 464.5
            if nx <= to_unsigned(46450, 32) then

                -- Node 2: PT08.S1 <= 1573.5
                if s1 <= to_unsigned(157350, 32) then

                    -- Both child leaves predict class 0
                    return '0';

                else
                    -- Node 6: C6H6 <= 15.35
                    if c6 <= to_unsigned(1535, 32) then
                        return '1';
                    else
                        return '0';
                    end if;
                end if;

            else
                -- Node 9: PT08.S1 <= 1333.5
                if s1 <= to_unsigned(133350, 32) then

                    -- Node 10: NOx <= 653.5
                    if nx <= to_unsigned(65350, 32) then
                        return '0';
                    else
                        return '1';
                    end if;

                else
                    -- Node 13: NOx <= 501
                    if nx <= to_unsigned(50100, 32) then
                        return '0';
                    else
                        return '1';
                    end if;
                end if;
            end if;

        else
            -- Node 16: C6H6 <= 19.55
            if c6 <= to_unsigned(1955, 32) then

                -- Node 17: NOx <= 520
                if nx <= to_unsigned(52000, 32) then

                    -- Node 18: PT08.S1 <= 1486
                    if s1 <= to_unsigned(148600, 32) then
                        return '0';
                    else
                        return '1';
                    end if;

                else
                    -- Node 21: NO2 <= 138
                    if n2 <= to_unsigned(13800, 32) then
                        return '0';
                    else
                        return '1';
                    end if;
                end if;

            else
                -- Node 24: NOx <= 221.5
                if nx <= to_unsigned(22150, 32) then

                    -- Node 25: PT08.S1 <= 1462.5
                    if s1 <= to_unsigned(146250, 32) then
                        return '0';
                    else
                        return '1';
                    end if;

                else
                    -- Both child leaves predict class 1
                    return '1';
                end if;
            end if;
        end if;

    end function;

begin

    process(clk)
    begin
        if rising_edge(clk) then

            if rst = '1' then
                class_out <= '0';
                done <= '0';

            else
                done <= '0';

                if start = '1' then

                    class_out <= classify(
                        unsigned(c6h6_in),
                        unsigned(nox_in),
                        unsigned(no2_in),
                        unsigned(s1_in),
                        unsigned(s5_in)
                    );

                    done <= '1';

                end if;
            end if;

        end if;
    end process;

end architecture Behavioral;

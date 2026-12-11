
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_pollution_decision_tree is
end entity;

architecture sim of tb_pollution_decision_tree is

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal start     : std_logic := '0';

    signal c6h6_in   : std_logic_vector(31 downto 0);
    signal nox_in    : std_logic_vector(31 downto 0);
    signal no2_in    : std_logic_vector(31 downto 0);
    signal s1_in     : std_logic_vector(31 downto 0);
    signal s5_in     : std_logic_vector(31 downto 0);

    signal class_out : std_logic;
    signal done      : std_logic;

begin

    -- 10 ns clock
    clk <= not clk after 5 ns;

    -- DUT
    uut: entity work.pollution_decision_tree
        port map (
            clk       => clk,
            rst       => rst,
            start     => start,
            c6h6_in   => c6h6_in,
            nox_in    => nox_in,
            no2_in    => no2_in,
            s1_in     => s1_in,
            s5_in     => s5_in,
            class_out => class_out,
            done      => done
        );

    stimulus: process
    begin

        -- Reset
        rst <= '1';
        wait for 20 ns;
        rst <= '0';
        wait until falling_edge(clk);

        -- TEST 1: Expected class 0
        c6h6_in <= std_logic_vector(to_unsigned(1000, 32));
        nox_in  <= std_logic_vector(to_unsigned(20000, 32));
        no2_in  <= std_logic_vector(to_unsigned(5000, 32));
        s1_in   <= std_logic_vector(to_unsigned(120000, 32));
        s5_in   <= std_logic_vector(to_unsigned(100000, 32));

        start <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;

        assert done = '1' and class_out = '0'
            report "TEST 1 FAILED"
            severity error;

        report "TEST 1 PASSED: Class 0" severity note;

        wait until falling_edge(clk);
        start <= '0';

        -- TEST 2: Expected class 1
        c6h6_in <= std_logic_vector(to_unsigned(1500, 32));
        nox_in  <= std_logic_vector(to_unsigned(20000, 32));
        no2_in  <= std_logic_vector(to_unsigned(5000, 32));
        s1_in   <= std_logic_vector(to_unsigned(160000, 32));
        s5_in   <= std_logic_vector(to_unsigned(100000, 32));

        start <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;

        assert done = '1' and class_out = '1'
            report "TEST 2 FAILED"
            severity error;

        report "TEST 2 PASSED: Class 1" severity note;

        wait until falling_edge(clk);
        start <= '0';

        -- TEST 3: Expected class 1
        c6h6_in <= std_logic_vector(to_unsigned(1800, 32));
        nox_in  <= std_logic_vector(to_unsigned(30000, 32));
        no2_in  <= std_logic_vector(to_unsigned(15000, 32));
        s1_in   <= std_logic_vector(to_unsigned(160000, 32));
        s5_in   <= std_logic_vector(to_unsigned(100000, 32));

        start <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;

        assert done = '1' and class_out = '1'
            report "TEST 3 FAILED"
            severity error;

        report "TEST 3 PASSED: Class 1" severity note;

        wait until falling_edge(clk);
        start <= '0';

        report "ALL POLLUTION VHDL TESTS PASSED!"
            severity note;

        wait;
    end process;

end architecture sim;

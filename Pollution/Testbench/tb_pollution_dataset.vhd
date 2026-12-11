library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_pollution_dataset is
end entity;

architecture simulation of tb_pollution_dataset is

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

    clk <= not clk after 5 ns;

    dut: entity work.pollution_decision_tree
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

        file vectors : text open read_mode is
            "Pollution/Testbench/pollution_test_vectors.txt";

        variable row : line;

        variable c6h6_value : integer;
        variable nox_value  : integer;
        variable no2_value  : integer;
        variable s1_value   : integer;
        variable s5_value   : integer;
        variable expected  : integer;

        variable total_tests : integer := 0;
        variable errors      : integer := 0;

    begin

        rst <= '1';
        wait for 20 ns;

        wait until falling_edge(clk);
        rst <= '0';

        while not endfile(vectors) loop

            readline(vectors, row);

            read(row, c6h6_value);
            read(row, nox_value);
            read(row, no2_value);
            read(row, s1_value);
            read(row, s5_value);
            read(row, expected);

            wait until falling_edge(clk);

            c6h6_in <= std_logic_vector(
                to_unsigned(c6h6_value, 32));

            nox_in <= std_logic_vector(
                to_unsigned(nox_value, 32));

            no2_in <= std_logic_vector(
                to_unsigned(no2_value, 32));

            s1_in <= std_logic_vector(
                to_unsigned(s1_value, 32));

            s5_in <= std_logic_vector(
                to_unsigned(s5_value, 32));

            start <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            total_tests := total_tests + 1;

            if done /= '1' then
                errors := errors + 1;
                report "ERROR: Done signal not asserted";
            elsif expected = 0 and class_out /= '0' then
                errors := errors + 1;
            elsif expected = 1 and class_out /= '1' then
                errors := errors + 1;
            end if;

            start <= '0';

        end loop;

        report "--------------------------------";
        report "POLLUTION DATASET VERIFICATION";
        report "Total tests: " & integer'image(total_tests);
        report "Failed tests: " & integer'image(errors);
        report "Passed tests: " &
            integer'image(total_tests - errors);

        if errors = 0 then
            report "ALL DATASET TESTS PASSED!";
        else
            assert false
                report "DATASET VERIFICATION FAILED!"
                severity failure;
        end if;

        wait;

    end process;

end architecture;

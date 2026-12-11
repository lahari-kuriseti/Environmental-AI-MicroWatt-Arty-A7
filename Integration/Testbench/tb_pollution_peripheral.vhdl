library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

library work;
use work.wishbone_types.all;

entity tb_pollution_peripheral is
end entity;

architecture Behavioral of tb_pollution_peripheral is

    signal clk : std_ulogic := '0';
    signal rst : std_ulogic := '1';

    signal wb_in : wb_io_master_out :=
        wb_io_master_out_init;

    signal wb_out : wb_io_slave_out;

    constant CLK_PERIOD : time := 10 ns;

begin

    clk <= not clk after CLK_PERIOD / 2;

    DUT : entity work.pollution_peripheral
        port map (
            clk    => clk,
            rst    => rst,
            wb_in  => wb_in,
            wb_out => wb_out
        );

    stimulus : process

        procedure wb_write(
            addr  : natural;
            value : natural
        ) is
        begin
            wait until falling_edge(clk);

            wb_in.adr <= std_ulogic_vector(
                to_unsigned(addr, 30));

            wb_in.dat <= std_ulogic_vector(
                to_unsigned(value, 32));

            wb_in.sel <= "1111";
            wb_in.we  <= '1';
            wb_in.cyc <= '1';
            wb_in.stb <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            assert wb_out.ack = '1'
                report "Wishbone write ACK failed"
                severity failure;

            wb_in <= wb_io_master_out_init;

            wait until rising_edge(clk);
        end procedure;


        procedure wb_read(
            addr : natural;
            variable value : out natural
        ) is
        begin
            wait until falling_edge(clk);

            wb_in.adr <= std_ulogic_vector(
                to_unsigned(addr, 30));

            wb_in.sel <= "1111";
            wb_in.we  <= '0';
            wb_in.cyc <= '1';
            wb_in.stb <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            assert wb_out.ack = '1'
                report "Wishbone read ACK failed"
                severity failure;

            value := to_integer(unsigned(wb_out.dat));

            wb_in <= wb_io_master_out_init;

            wait until rising_edge(clk);
        end procedure;


        procedure run_test(
            c6h6     : natural;
            nox      : natural;
            no2      : natural;
            s1       : natural;
            s5       : natural;
            expected : natural;
            test_no  : natural
        ) is
            variable status_value : natural;
            variable result_value : natural;
            variable read_value   : natural;
        begin

            -- Write environmental inputs
            wb_write(0, c6h6);
            wb_write(1, nox);
            wb_write(2, no2);
            wb_write(3, s1);
            wb_write(4, s5);

            -- Verify input register
            wb_read(0, read_value);

            assert read_value = c6h6
                report "Input register readback failed"
                severity failure;

            -- Start classification
            wb_write(5, 1);

            -- Poll completion status
            status_value := 0;

            for i in 1 to 20 loop
                wb_read(6, status_value);

                exit when status_value = 1;
            end loop;

            assert status_value = 1
                report "Classification timeout"
                severity failure;

            -- Read classification result
            wb_read(7, result_value);

            assert result_value = expected
                report "TEST " &
                       integer'image(test_no) &
                       " FAILED"
                severity failure;

            report "TEST " &
                   integer'image(test_no) &
                   " PASSED: Class = " &
                   integer'image(result_value);

        end procedure;

        variable reset_status : natural;

    begin

        -- Reset system
        rst <= '1';
        wait for 20 ns;
        wait until falling_edge(clk);
        rst <= '0';

        wb_read(6, reset_status);

        assert reset_status = 0
            report "Reset status failed"
            severity failure;

        -- Test 1: Normal pollution
        run_test(
            1000, 20000, 10000,
            120000, 100000, 0, 1
        );

        -- Test 2: High pollution
        run_test(
            2500, 40000, 18000,
            170000, 150000, 1, 2
        );

        -- Test 3: High pollution
        run_test(
            1400, 30000, 12000,
            180000, 120000, 1, 3
        );

        -- Test 4: Return to normal
        run_test(
            1200, 15000, 9000,
            110000, 90000, 0, 4
        );

        -- Test 5: Decision threshold boundary
        run_test(
            1675, 46450, 10000,
            157350, 100000, 0, 5
        );

        report "ALL WISHBONE POLLUTION TESTS PASSED!";

        stop;
        wait;

    end process;

end architecture Behavioral;


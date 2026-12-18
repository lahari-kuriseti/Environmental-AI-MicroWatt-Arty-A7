
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

library work;
use work.wishbone_types.all;

entity tb_flood_peripheral is
end entity;

architecture sim of tb_flood_peripheral is

    constant T_CLK : time := 10 ns;

    signal clk : std_ulogic := '0';
    signal rst : std_ulogic := '1';

    signal wb_in : wb_io_master_out :=
        wb_io_master_out_init;

    signal wb_out : wb_io_slave_out;

begin

    clk <= not clk after T_CLK / 2;

    dut : entity work.flood_peripheral
        port map (
            clk    => clk,
            rst    => rst,
            wb_in  => wb_in,
            wb_out => wb_out
        );

    stim : process

        file vectors : text open read_mode is
            "Flood/Testbench/test_vectors.txt";

        variable l : line;

        type input_array is array (0 to 4) of integer;
        variable rainfall : input_array;

        variable expected : integer;
        variable data     : std_logic_vector(31 downto 0);
        variable count    : integer := 0;
        variable completed : boolean;

        -- Wishbone write transaction
        procedure wb_write(
            addr  : natural;
            value : natural
        ) is
        begin
            wait until falling_edge(clk);

            wb_in.adr <= std_ulogic_vector(
                to_unsigned(addr, wb_in.adr'length));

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

            assert wb_out.stall = '0'
                report "Unexpected write stall"
                severity failure;

            wb_in.cyc <= '0';
            wb_in.stb <= '0';
            wb_in.we  <= '0';

            wait until rising_edge(clk);
        end procedure;

        -- Wishbone read transaction
        procedure wb_read(
            addr  : natural;
            variable value :
                out std_logic_vector(31 downto 0)
        ) is
        begin
            wait until falling_edge(clk);

            wb_in.adr <= std_ulogic_vector(
                to_unsigned(addr, wb_in.adr'length));

            wb_in.sel <= "1111";
            wb_in.we  <= '0';
            wb_in.cyc <= '1';
            wb_in.stb <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            assert wb_out.ack = '1'
                report "Wishbone read ACK failed"
                severity failure;

            assert wb_out.stall = '0'
                report "Unexpected read stall"
                severity failure;

            value := wb_out.dat;

            wb_in.cyc <= '0';
            wb_in.stb <= '0';

            wait until rising_edge(clk);
        end procedure;

    begin

        -- Reset
        rst <= '1';
        wait for 3 * T_CLK;
        wait until falling_edge(clk);
        rst <= '0';

        -- Verify reset status and result
        wb_read(6, data);

        assert data = x"00000000"
            report "Status reset failed"
            severity failure;

        wb_read(7, data);

        assert data = x"00000000"
            report "Result reset failed"
            severity failure;

        for i in 0 to 4 loop
            wb_read(i, data);

            assert data = x"00000000"
                report "Input register reset failed"
                severity failure;
        end loop;

        -- Read all Flood test vectors
        while not endfile(vectors) loop

            readline(vectors, l);

            if l'length > 0 then

                for i in 0 to 4 loop
                    read(l, rainfall(i));
                end loop;

                read(l, expected);

                -- Write five rainfall inputs
                for i in 0 to 4 loop
                    wb_write(i, rainfall(i));
                end loop;

                -- Verify all five input registers
                for i in 0 to 4 loop
                    wb_read(i, data);

                    assert unsigned(data) =
                        to_unsigned(rainfall(i), 32)
                        report "Rainfall register mismatch"
                        severity failure;
                end loop;

                -- Start classification
                wb_write(5, 1);

                -- Poll status register
                completed := false;

                for attempt in 1 to 20 loop

                    wb_read(6, data);

                    if data(0) = '1' then

                        assert data(1) = '0'
                            report "Busy remains high"
                            severity failure;

                        completed := true;
                        exit;

                    end if;

                end loop;

                assert completed
                    report "Flood classifier timeout"
                    severity failure;

                -- Read prediction
                wb_read(7, data);

                assert unsigned(data) =
                    to_unsigned(expected, 32)
                    report "Prediction mismatch at vector " &
                        integer'image(count + 1)
                    severity failure;

                count := count + 1;

                report "FLOOD WB TEST " &
                    integer'image(count) &
                    " PASSED: Prediction = " &
                    integer'image(expected)
                    severity note;

            end if;

        end loop;

        assert count = 139
            report "Unexpected test vector count"
            severity failure;

        report "TOTAL FLOOD WISHBONE TESTS: " &
            integer'image(count)
            severity note;

        report "ALL FLOOD WISHBONE TESTS PASSED!"
            severity note;

        std.env.finish;
        wait;

    end process;

end architecture sim;

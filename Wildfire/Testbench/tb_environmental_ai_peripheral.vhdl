library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_environmental_ai_peripheral is
end entity tb_environmental_ai_peripheral;

architecture sim of tb_environmental_ai_peripheral is
    constant CLK_PERIOD : time := 10 ns;

    signal clk          : std_logic := '0';
    signal rst          : std_logic := '1';
    signal wb_adr_i     : std_logic_vector(7 downto 0) := (others => '0');
    signal wb_dat_i     : std_logic_vector(31 downto 0) := (others => '0');
    signal wb_dat_o     : std_logic_vector(31 downto 0);
    signal wb_we_i      : std_logic := '0';
    signal wb_stb_i     : std_logic := '0';
    signal wb_cyc_i     : std_logic := '0';
    signal wb_ack_o     : std_logic;
    signal hazard_sel_o : std_logic_vector(1 downto 0);
    signal start_o      : std_logic;
    signal risk_o       : unsigned(1 downto 0);
    signal done_o       : std_logic;
begin
    clk <= not clk after CLK_PERIOD / 2;

    uut : entity work.environmental_ai_peripheral
        generic map (
            ADDR_WIDTH => 8
        )
        port map (
            clk          => clk,
            rst          => rst,
            wb_adr_i     => wb_adr_i,
            wb_dat_i     => wb_dat_i,
            wb_dat_o     => wb_dat_o,
            wb_we_i      => wb_we_i,
            wb_stb_i     => wb_stb_i,
            wb_cyc_i     => wb_cyc_i,
            wb_ack_o     => wb_ack_o,
            hazard_sel_o => hazard_sel_o,
            start_o      => start_o,
            risk_o       => risk_o,
            done_o       => done_o
        );

    stim : process
        file vec_file     : text;
        variable f_status   : file_open_status;
        variable line_buf   : line;
        variable v0, v1, v2 : integer;
        variable v3, v4, v5 : integer;
        variable exp_int    : integer;
        variable comma      : character;
        variable read_val   : std_logic_vector(31 downto 0);
        variable got_class  : integer;
        variable tested     : integer := 0;
        variable errors     : integer := 0;

        procedure wb_write(constant addr : in std_logic_vector(7 downto 0);
                           constant data : in std_logic_vector(31 downto 0)) is
        begin
            wait until rising_edge(clk);
            wb_adr_i <= addr;
            wb_dat_i <= data;
            wb_we_i  <= '1';
            wb_stb_i <= '1';
            wb_cyc_i <= '1';
            loop
                wait until rising_edge(clk);
                exit when wb_ack_o = '1';
            end loop;
            wb_we_i  <= '0';
            wb_stb_i <= '0';
            wb_cyc_i <= '0';
        end procedure;

        procedure wb_read(constant addr : in std_logic_vector(7 downto 0);
                          variable data_out : out std_logic_vector(31 downto 0)) is
        begin
            wait until rising_edge(clk);
            wb_adr_i <= addr;
            wb_we_i  <= '0';
            wb_stb_i <= '1';
            wb_cyc_i <= '1';
            loop
                wait until rising_edge(clk);
                exit when wb_ack_o = '1';
            end loop;
            data_out := wb_dat_o;
            wb_stb_i <= '0';
            wb_cyc_i <= '0';
        end procedure;
    begin
        rst <= '1';
        wait for 3 * CLK_PERIOD;
        wait until rising_edge(clk);
        rst <= '0';
        wait until rising_edge(clk);

        wb_write(x"08", x"00000002");

        file_open(f_status, vec_file, "vectors/test_vectors.csv", read_mode);
        assert f_status = open_ok
            report "Could not open vectors/test_vectors.csv"
            severity failure;

        if not endfile(vec_file) then
            readline(vec_file, line_buf);
        end if;

        while (not endfile(vec_file)) and (tested < 25) loop
            readline(vec_file, line_buf);
            if line_buf'length > 0 then
                read(line_buf, v0); read(line_buf, comma);
                read(line_buf, v1); read(line_buf, comma);
                read(line_buf, v2); read(line_buf, comma);
                read(line_buf, v3); read(line_buf, comma);
                read(line_buf, v4); read(line_buf, comma);
                read(line_buf, v5); read(line_buf, comma);
                read(line_buf, exp_int);

                wb_write(x"10", std_logic_vector(to_unsigned(v0, 32)));
                wb_write(x"14", std_logic_vector(to_unsigned(v1, 32)));
                wb_write(x"18", std_logic_vector(to_unsigned(v2, 32)));
                wb_write(x"1C", std_logic_vector(to_unsigned(v3, 32)));
                wb_write(x"20", std_logic_vector(to_unsigned(v4, 32)));
                wb_write(x"24", std_logic_vector(to_unsigned(v5, 32)));

                wb_write(x"00", x"00000001");

                loop
                    wb_read(x"04", read_val);
                    exit when read_val(0) = '1';
                end loop;

                wb_read(x"28", read_val);
                got_class := to_integer(unsigned(read_val(1 downto 0)));
                tested := tested + 1;

                if got_class /= exp_int then
                    errors := errors + 1;
                    report "Wishbone mismatch on vector " & integer'image(tested) &
                           " got=" & integer'image(got_class) &
                           " expected=" & integer'image(exp_int)
                        severity warning;
                end if;
            end if;
        end loop;

        file_close(vec_file);

        report "Wishbone peripheral sim done: vectors=" & integer'image(tested) &
               " errors=" & integer'image(errors)
            severity note;

        assert errors = 0
            report "Wishbone testbench failed"
            severity error;

        std.env.stop;
    end process stim;
end architecture sim;

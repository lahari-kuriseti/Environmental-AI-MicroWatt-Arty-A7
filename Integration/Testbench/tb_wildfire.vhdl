library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_wildfire is
end entity tb_wildfire;

architecture sim of tb_wildfire is
    constant CLK_PERIOD : time := 10 ns;

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal start : std_logic := '0';
    signal in0   : unsigned(15 downto 0) := (others => '0');
    signal in1   : unsigned(15 downto 0) := (others => '0');
    signal in2   : unsigned(15 downto 0) := (others => '0');
    signal in3   : unsigned(15 downto 0) := (others => '0');
    signal in4   : unsigned(15 downto 0) := (others => '0');
    signal in5   : unsigned(15 downto 0) := (others => '0');
    signal risk  : unsigned(1 downto 0);
    signal done  : std_logic;
begin
    clk <= not clk after CLK_PERIOD / 2;

    uut : entity work.wildfire_ai
        port map (
            clk   => clk,
            rst   => rst,
            start => start,
            in0   => in0,
            in1   => in1,
            in2   => in2,
            in3   => in3,
            in4   => in4,
            in5   => in5,
            risk  => risk,
            done  => done
        );

    stim_proc : process
        file vec_file     : text;
        variable f_status   : file_open_status;
        variable line_buf   : line;
        variable v0, v1, v2 : integer;
        variable v3, v4, v5 : integer;
        variable exp_int    : integer;
        variable comma      : character;
        variable line_no    : integer := 0;
        variable vec_count  : integer := 0;
        variable mismatches : integer := 0;
        variable exp_vec    : unsigned(1 downto 0);
    begin
        rst   <= '1';
        start <= '0';
        wait for 2 * CLK_PERIOD;
        wait until rising_edge(clk);
        rst <= '0';
        wait until rising_edge(clk);

        file_open(f_status, vec_file, "vectors/test_vectors.csv", read_mode);
        assert f_status = open_ok
            report "Failed to open vectors/test_vectors.csv"
            severity failure;

        -- Skip CSV header line
        if not endfile(vec_file) then
            readline(vec_file, line_buf);
        end if;

        while not endfile(vec_file) loop
            readline(vec_file, line_buf);
            line_no := line_no + 1;
            if line_buf'length > 0 then
                read(line_buf, v0);
                read(line_buf, comma);
                read(line_buf, v1);
                read(line_buf, comma);
                read(line_buf, v2);
                read(line_buf, comma);
                read(line_buf, v3);
                read(line_buf, comma);
                read(line_buf, v4);
                read(line_buf, comma);
                read(line_buf, v5);
                read(line_buf, comma);
                read(line_buf, exp_int);

                in0   <= to_unsigned(v0, 16);
                in1   <= to_unsigned(v1, 16);
                in2   <= to_unsigned(v2, 16);
                in3   <= to_unsigned(v3, 16);
                in4   <= to_unsigned(v4, 16);
                in5   <= to_unsigned(v5, 16);
                start <= '1';
                wait until rising_edge(clk);
                start <= '0';

                -- Wait for done strobe (1 cycle after start in registered design)
                wait until done = '1';
                wait for 1 ns;

                exp_vec := to_unsigned(exp_int, 2);
                vec_count := vec_count + 1;

                if risk /= exp_vec then
                    mismatches := mismatches + 1;
                    report "Mismatch at vector " & integer'image(vec_count) &
                           " (CSV line " & integer'image(line_no + 1) & ")" &
                           " got=" & integer'image(to_integer(risk)) &
                           " expected=" & integer'image(exp_int)
                        severity warning;
                end if;

                wait until rising_edge(clk);
            end if;
        end loop;

        file_close(vec_file);

        report "GHDL simulation finished: vectors=" & integer'image(vec_count) &
               " mismatches=" & integer'image(mismatches)
            severity note;

        assert mismatches = 0
            report "Testbench failed with " & integer'image(mismatches) & " mismatches"
            severity error;

        std.env.stop;
    end process stim_proc;
end architecture sim;

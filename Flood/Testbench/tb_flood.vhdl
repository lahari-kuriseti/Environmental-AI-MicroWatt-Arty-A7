-- tb_flood.vhd
-- Self-checking testbench for flood_ai.
-- Reads test_vectors.txt (x0 x1 x2 x3 x4 expected_class, one vector per line). The expected class comes
-- from the integer Python model (flood_training.py / export_vhdl.py), so a mismatch means the VHDL
-- differs from the model. Also checks the handshake: `done` must be high exactly one clock after `start`
-- and low otherwise.  Prints the number of vectors and mismatches; fails the simulation if any mismatch.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_flood is
end entity;

architecture sim of tb_flood is
    constant T_CLK : time := 10 ns;
    signal clk, rst, start : std_logic := '0';
    signal x0, x1, x2, x3, x4 : unsigned(15 downto 0) := (others => '0');
    signal prediction : std_logic_vector(1 downto 0);
    signal done : std_logic;
    signal finished : boolean := false;
begin
    dut : entity work.flood_ai
        port map (clk => clk, rst => rst, x0 => x0, x1 => x1, x2 => x2, x3 => x3, x4 => x4,
                  start => start, prediction => prediction, done => done);

    clk_gen : process
    begin
        while not finished loop
            clk <= '0'; wait for T_CLK / 2;
            clk <= '1'; wait for T_CLK / 2;
        end loop;
        wait;
    end process;

    stim : process
        file     f   : text open read_mode is "test_vectors.txt";
        variable l   : line;
        variable a0, a1, a2, a3, a4, expd : integer;
        variable n_vec, n_bad, n_proto : integer := 0;
        variable got : integer;
    begin
        rst <= '1';
        wait for 3 * T_CLK;
        wait until falling_edge(clk);
        rst <= '0';

        while not endfile(f) loop
            readline(f, l);
            if l'length > 0 then
                read(l, a0); read(l, a1); read(l, a2); read(l, a3); read(l, a4); read(l, expd);

                wait until falling_edge(clk);          -- change inputs away from the rising edge
                if done /= '0' then                    -- previous rising edge had start = 0
                    n_proto := n_proto + 1;
                    report "handshake: done high without start" severity error;
                end if;
                x0 <= to_unsigned(a0, 16); x1 <= to_unsigned(a1, 16); x2 <= to_unsigned(a2, 16);
                x3 <= to_unsigned(a3, 16); x4 <= to_unsigned(a4, 16);
                start <= '1';

                wait until falling_edge(clk);          -- exactly one rising edge with start = 1 has passed
                start <= '0';
                if done /= '1' then
                    n_proto := n_proto + 1;
                    report "handshake: done not high one clock after start (vector " & integer'image(n_vec + 1) & ")" severity error;
                end if;
                got := to_integer(unsigned(prediction));
                n_vec := n_vec + 1;
                if got /= expd then
                    n_bad := n_bad + 1;
                    report "MISMATCH vector " & integer'image(n_vec) & ": inputs " & integer'image(a0) & " " &
                           integer'image(a1) & " " & integer'image(a2) & " " & integer'image(a3) & " " &
                           integer'image(a4) & "  expected " & integer'image(expd) & "  got " & integer'image(got)
                           severity error;
                end if;
            end if;
        end loop;

        wait until falling_edge(clk);
        report "RESULT: vectors=" & integer'image(n_vec) & "  mismatches=" & integer'image(n_bad) &
               "  handshake_errors=" & integer'image(n_proto) severity note;
        if n_bad = 0 and n_proto = 0 then
            report "PASS: VHDL matches the integer Python model on all vectors" severity note;
        else
            report "FAIL" severity failure;
        end if;
        finished <= true;
        wait;
    end process;
end architecture;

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
  type vec12_t is array (0 to 11) of unsigned(15 downto 0);
  signal ins   : vec12_t := (others => (others => '0'));
  signal risk  : unsigned(1 downto 0);
  signal done  : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  uut : entity work.wildfire_ai
    port map (
      clk   => clk,
      rst   => rst,
      start => start,
      in0   => ins(0),  in1  => ins(1),  in2  => ins(2),  in3  => ins(3),
      in4   => ins(4),  in5  => ins(5),  in6  => ins(6),  in7  => ins(7),
      in8   => ins(8),  in9  => ins(9),  in10 => ins(10), in11 => ins(11),
      risk  => risk,
      done  => done
    );

  stim : process
    file vec_file     : text;
    variable f_status : file_open_status;
    variable line_buf : line;
    variable v        : integer;
    variable exp_int  : integer;
    variable comma    : character;
    variable tested   : integer := 0;
    variable errs     : integer := 0;
  begin
    rst <= '1';
    wait for 3 * CLK_PERIOD;
    wait until rising_edge(clk);
    rst <= '0';

    file_open(f_status, vec_file, "vectors/test_vectors.csv", read_mode);
    assert f_status = open_ok report "Could not open vectors/test_vectors.csv" severity failure;
    if not endfile(vec_file) then
      readline(vec_file, line_buf); -- skip header
    end if;

    while not endfile(vec_file) loop
      readline(vec_file, line_buf);
      if line_buf'length > 0 then
        for i in 0 to 11 loop
          read(line_buf, v);
          read(line_buf, comma);
          ins(i) <= to_unsigned(v, 16);
        end loop;
        read(line_buf, exp_int);

        wait until rising_edge(clk);
        start <= '1';
        wait until rising_edge(clk);
        start <= '0';
        wait until rising_edge(clk) and done = '1';

        tested := tested + 1;
        if to_integer(risk) /= exp_int then
          errs := errs + 1;
          report "Mismatch on row " & integer'image(tested) &
                 " got=" & integer'image(to_integer(risk)) &
                 " exp=" & integer'image(exp_int) severity warning;
        end if;
      end if;
    end loop;

    file_close(vec_file);
    report "GHDL 12-feat core sim done: vectors=" & integer'image(tested) &
           " mismatches=" & integer'image(errs) severity note;
    assert errs = 0 report "tb_wildfire failed" severity error;
    std.env.stop;
  end process stim;
end architecture sim;

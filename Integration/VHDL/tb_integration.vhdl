library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_integration is
end entity tb_integration;

architecture sim of tb_integration is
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
  signal done_o       : std_logic;
  signal risk_o       : std_logic_vector(1 downto 0);
begin
  clk <= not clk after CLK_PERIOD / 2;

  uut : entity work.environmental_ai_peripheral
    generic map ( ADDR_WIDTH => 8 )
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
      done_o       => done_o,
      risk_o       => risk_o
    );

  stim : process
    file vec_file      : text;
    variable f_status  : file_open_status;
    variable line_buf  : line;
    variable v         : integer;
    variable exp_int   : integer;
    variable comma     : character;
    variable read_val  : std_logic_vector(31 downto 0);
    variable got_class : integer;
    variable p_cnt     : integer := 0;
    variable p_err     : integer := 0;
    variable f_cnt     : integer := 0;
    variable f_err     : integer := 0;
    variable w_cnt     : integer := 0;
    variable w_err     : integer := 0;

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

    procedure wb_read(constant addr     : in  std_logic_vector(7 downto 0);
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

    -- 1. POLLUTION (HAZARD_SELECT = 0, 5 x 32-bit inputs)
    wb_write(x"08", x"00000000");
    file_open(f_status, vec_file, "Integration/VHDL/pollution_test_vectors.txt", read_mode);
    assert f_status = open_ok report "Could not open pollution_test_vectors.txt" severity failure;
    while (not endfile(vec_file)) and (p_cnt < 10) loop
      readline(vec_file, line_buf);
      if line_buf'length > 0 then
        for i in 0 to 4 loop
          read(line_buf, v);
          wb_write(std_logic_vector(to_unsigned(16 + i * 4, 8)),
                   std_logic_vector(to_signed(v, 32)));
        end loop;
        read(line_buf, exp_int);
        wb_write(x"00", x"00000001");
        loop
          wb_read(x"04", read_val);
          exit when read_val(0) = '1';
        end loop;
        wb_read(x"40", read_val);
        got_class := to_integer(unsigned(read_val(1 downto 0)));
        p_cnt := p_cnt + 1;
        if got_class /= exp_int then
          p_err := p_err + 1;
          report "Pollution mismatch row " & integer'image(p_cnt) &
                 " got=" & integer'image(got_class) & " exp=" & integer'image(exp_int) severity warning;
        end if;
      end if;
    end loop;
    file_close(vec_file);

    -- 2. FLOOD (HAZARD_SELECT = 1, 5 x 16-bit inputs)
    wb_write(x"08", x"00000001");
    file_open(f_status, vec_file, "Integration/VHDL/flood_test_vectors.txt", read_mode);
    assert f_status = open_ok report "Could not open flood_test_vectors.txt" severity failure;
    while (not endfile(vec_file)) and (f_cnt < 10) loop
      readline(vec_file, line_buf);
      if line_buf'length > 0 then
        for i in 0 to 4 loop
          read(line_buf, v);
          wb_write(std_logic_vector(to_unsigned(16 + i * 4, 8)),
                   std_logic_vector(to_unsigned(v, 32)));
        end loop;
        read(line_buf, exp_int);
        wb_write(x"00", x"00000001");
        loop
          wb_read(x"04", read_val);
          exit when read_val(0) = '1';
        end loop;
        wb_read(x"40", read_val);
        got_class := to_integer(unsigned(read_val(1 downto 0)));
        f_cnt := f_cnt + 1;
        if got_class /= exp_int then
          f_err := f_err + 1;
          report "Flood mismatch row " & integer'image(f_cnt) &
                 " got=" & integer'image(got_class) & " exp=" & integer'image(exp_int) severity warning;
        end if;
      end if;
    end loop;
    file_close(vec_file);

    -- 3. WILDFIRE (HAZARD_SELECT = 2, 12 x 16-bit inputs)
    wb_write(x"08", x"00000002");
    file_open(f_status, vec_file, "Integration/VHDL/wildfire_test_vectors.csv", read_mode);
    assert f_status = open_ok report "Could not open wildfire_test_vectors.csv" severity failure;
    if not endfile(vec_file) then
      readline(vec_file, line_buf); -- skip header
    end if;
    while (not endfile(vec_file)) and (w_cnt < 272) loop
      readline(vec_file, line_buf);
      if line_buf'length > 0 then
        for i in 0 to 11 loop
          read(line_buf, v);
          read(line_buf, comma);
          wb_write(std_logic_vector(to_unsigned(16 + i * 4, 8)),
                   std_logic_vector(to_unsigned(v, 32)));
        end loop;
        read(line_buf, exp_int);
        wb_write(x"00", x"00000001");
        loop
          wb_read(x"04", read_val);
          exit when read_val(0) = '1';
        end loop;
        wb_read(x"40", read_val);
        got_class := to_integer(unsigned(read_val(1 downto 0)));
        w_cnt := w_cnt + 1;
        if got_class /= exp_int then
          w_err := w_err + 1;
          report "Wildfire mismatch row " & integer'image(w_cnt) &
                 " got=" & integer'image(got_class) & " exp=" & integer'image(exp_int) severity warning;
        end if;
      end if;
    end loop;
    file_close(vec_file);

    report "Integration sim done | Pollution: " & integer'image(p_cnt) & " (" & integer'image(p_err) & " err)" &
           " | Flood: " & integer'image(f_cnt) & " (" & integer'image(f_err) & " err)" &
           " | Wildfire: " & integer'image(w_cnt) & " (" & integer'image(w_err) & " err)" severity note;
    assert (p_err = 0) and (f_err = 0) and (w_err = 0) report "Integration testbench failed" severity error;
    std.env.stop;
  end process stim;
end architecture sim;

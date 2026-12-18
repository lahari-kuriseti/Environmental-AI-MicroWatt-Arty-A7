library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity environmental_ai_peripheral is
  generic (
    ADDR_WIDTH : integer := 8
  );
  port (
    clk          : in  std_logic;
    rst          : in  std_logic;
    wb_adr_i     : in  std_logic_vector(ADDR_WIDTH - 1 downto 0);
    wb_dat_i     : in  std_logic_vector(31 downto 0);
    wb_dat_o     : out std_logic_vector(31 downto 0);
    wb_we_i      : in  std_logic;
    wb_stb_i     : in  std_logic;
    wb_cyc_i     : in  std_logic;
    wb_ack_o     : out std_logic;
    hazard_sel_o : out std_logic_vector(1 downto 0);
    done_o       : out std_logic;
    risk_o       : out std_logic_vector(1 downto 0)
  );
end entity environmental_ai_peripheral;

architecture rtl of environmental_ai_peripheral is
  type input_arr32_t is array (0 to 11) of std_logic_vector(31 downto 0);
  signal reg_inputs     : input_arr32_t := (others => (others => '0'));
  signal reg_hazard_sel : std_logic_vector(1 downto 0) := "00";
  signal reg_done       : std_logic := '0';
  signal reg_result     : std_logic_vector(1 downto 0) := "00";
  signal start_pulse    : std_logic := '0';
  signal wb_ack_reg     : std_logic := '0';
  signal wb_read_data   : std_logic_vector(31 downto 0) := (others => '0');
  signal addr_low       : std_logic_vector(7 downto 0);

  signal start_poll, start_flood, start_fire : std_logic;
  signal poll_done, flood_done, fire_done    : std_logic;
  signal poll_class                          : std_logic;
  signal flood_pred                          : std_logic_vector(1 downto 0);
  signal fire_risk                           : unsigned(1 downto 0);
begin
  addr_low     <= wb_adr_i(7 downto 0);
  wb_ack_o     <= wb_ack_reg;
  wb_dat_o     <= wb_read_data;
  hazard_sel_o <= reg_hazard_sel;
  done_o       <= reg_done;
  risk_o       <= reg_result;

  start_poll  <= start_pulse when reg_hazard_sel = "00" else '0';
  start_flood <= start_pulse when reg_hazard_sel = "01" else '0';
  start_fire  <= start_pulse when reg_hazard_sel = "10" else '0';

  -- Hazard 0: Pollution (5 x 32-bit inputs)
  u_pollution : entity work.pollution_decision_tree
    port map (
      clk       => clk,
      rst       => rst,
      start     => start_poll,
      c6h6_in   => reg_inputs(0),
      nox_in    => reg_inputs(1),
      no2_in    => reg_inputs(2),
      s1_in     => reg_inputs(3),
      s5_in     => reg_inputs(4),
      class_out => poll_class,
      done      => poll_done
    );

  -- Hazard 1: Flood (5 x 16-bit unsigned inputs)
  u_flood : entity work.flood_ai
    port map (
      clk        => clk,
      rst        => rst,
      start      => start_flood,
      x0         => unsigned(reg_inputs(0)(15 downto 0)),
      x1         => unsigned(reg_inputs(1)(15 downto 0)),
      x2         => unsigned(reg_inputs(2)(15 downto 0)),
      x3         => unsigned(reg_inputs(3)(15 downto 0)),
      x4         => unsigned(reg_inputs(4)(15 downto 0)),
      prediction => flood_pred,
      done       => flood_done
    );

  -- Hazard 2: Wildfire (12 x 16-bit unsigned inputs)
  u_wildfire : entity work.wildfire_ai
    port map (
      clk   => clk,
      rst   => rst,
      start => start_fire,
      in0   => unsigned(reg_inputs(0)(15 downto 0)),
      in1   => unsigned(reg_inputs(1)(15 downto 0)),
      in2   => unsigned(reg_inputs(2)(15 downto 0)),
      in3   => unsigned(reg_inputs(3)(15 downto 0)),
      in4   => unsigned(reg_inputs(4)(15 downto 0)),
      in5   => unsigned(reg_inputs(5)(15 downto 0)),
      in6   => unsigned(reg_inputs(6)(15 downto 0)),
      in7   => unsigned(reg_inputs(7)(15 downto 0)),
      in8   => unsigned(reg_inputs(8)(15 downto 0)),
      in9   => unsigned(reg_inputs(9)(15 downto 0)),
      in10  => unsigned(reg_inputs(10)(15 downto 0)),
      in11  => unsigned(reg_inputs(11)(15 downto 0)),
      risk  => fire_risk,
      done  => fire_done
    );

  read_mux : process(addr_low, reg_hazard_sel, reg_done, reg_inputs, reg_result)
  begin
    wb_read_data <= (others => '0');
    case addr_low is
      when x"04"  => wb_read_data(0)          <= reg_done;
      when x"08"  => wb_read_data(1 downto 0) <= reg_hazard_sel;
      when x"10"  => wb_read_data             <= reg_inputs(0);
      when x"14"  => wb_read_data             <= reg_inputs(1);
      when x"18"  => wb_read_data             <= reg_inputs(2);
      when x"1C"  => wb_read_data             <= reg_inputs(3);
      when x"20"  => wb_read_data             <= reg_inputs(4);
      when x"24"  => wb_read_data             <= reg_inputs(5);
      when x"28"  => wb_read_data             <= reg_inputs(6);
      when x"2C"  => wb_read_data             <= reg_inputs(7);
      when x"30"  => wb_read_data             <= reg_inputs(8);
      when x"34"  => wb_read_data             <= reg_inputs(9);
      when x"38"  => wb_read_data             <= reg_inputs(10);
      when x"3C"  => wb_read_data             <= reg_inputs(11);
      when x"40"  => wb_read_data(1 downto 0) <= reg_result;
      when others => wb_read_data             <= (others => '0');
    end case;
  end process read_mux;

  wb_proc : process(clk)
    variable wb_xfer : boolean;
  begin
    if rising_edge(clk) then
      if rst = '1' then
        reg_inputs     <= (others => (others => '0'));
        reg_hazard_sel <= "00";
        reg_done       <= '0';
        reg_result     <= "00";
        start_pulse    <= '0';
        wb_ack_reg     <= '0';
      else
        start_pulse <= '0';
        wb_ack_reg  <= '0';

        if reg_hazard_sel = "00" and poll_done = '1' then
          reg_result <= '0' & poll_class;
          reg_done   <= '1';
        elsif reg_hazard_sel = "01" and flood_done = '1' then
          reg_result <= flood_pred;
          reg_done   <= '1';
        elsif reg_hazard_sel = "10" and fire_done = '1' then
          reg_result <= std_logic_vector(fire_risk);
          reg_done   <= '1';
        end if;

        wb_xfer := (wb_cyc_i = '1') and (wb_stb_i = '1') and (wb_ack_reg = '0');
        if wb_xfer then
          wb_ack_reg <= '1';
          if wb_we_i = '1' then
            case addr_low is
              when x"00" =>
                if wb_dat_i(0) = '1' then
                  reg_done    <= '0';
                  start_pulse <= '1';
                end if;
              when x"04" =>
                if wb_dat_i(0) = '1' then
                  reg_done <= '0';
                end if;
              when x"08" => reg_hazard_sel <= wb_dat_i(1 downto 0);
              when x"10" => reg_inputs(0)  <= wb_dat_i;
              when x"14" => reg_inputs(1)  <= wb_dat_i;
              when x"18" => reg_inputs(2)  <= wb_dat_i;
              when x"1C" => reg_inputs(3)  <= wb_dat_i;
              when x"20" => reg_inputs(4)  <= wb_dat_i;
              when x"24" => reg_inputs(5)  <= wb_dat_i;
              when x"28" => reg_inputs(6)  <= wb_dat_i;
              when x"2C" => reg_inputs(7)  <= wb_dat_i;
              when x"30" => reg_inputs(8)  <= wb_dat_i;
              when x"34" => reg_inputs(9)  <= wb_dat_i;
              when x"38" => reg_inputs(10) <= wb_dat_i;
              when x"3C" => reg_inputs(11) <= wb_dat_i;
              when others => null;
            end case;
          end if;
        end if;
      end if;
    end if;
  end process wb_proc;
end architecture rtl;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity wildfire_ai is
  port (
    clk   : in  std_logic;
    rst   : in  std_logic;
    start : in  std_logic;
    in0   : in  unsigned(15 downto 0);
    in1   : in  unsigned(15 downto 0);
    in2   : in  unsigned(15 downto 0);
    in3   : in  unsigned(15 downto 0);
    in4   : in  unsigned(15 downto 0);
    in5   : in  unsigned(15 downto 0);
    in6   : in  unsigned(15 downto 0);
    in7   : in  unsigned(15 downto 0);
    in8   : in  unsigned(15 downto 0);
    in9   : in  unsigned(15 downto 0);
    in10   : in  unsigned(15 downto 0);
    in11   : in  unsigned(15 downto 0);
    risk  : out unsigned(1 downto 0);
    done  : out std_logic
  );
end entity wildfire_ai;

architecture rtl of wildfire_ai is
  type input_vec_t is array (0 to 11) of unsigned(15 downto 0);
  signal in_reg    : input_vec_t := (others => (others => '0'));
  signal risk_comb : unsigned(1 downto 0) := "00";
  signal risk_reg  : unsigned(1 downto 0) := "00";
  signal done_reg  : std_logic := '0';
  signal busy_q    : std_logic := '0';
begin
  risk <= risk_reg;
  done <= done_reg;

  tree_eval : process(in_reg)
  begin
    risk_comb <= "00";
    if in_reg(6) <= 1850 then
      if in_reg(3) <= 2316 then
        if in_reg(9) <= 7903 then
          if in_reg(0) <= 1764 then
            if in_reg(1) <= 1339 then
              risk_comb <= "00";
            else
              risk_comb <= "00";
            end if;
          else
            if in_reg(6) <= 1250 then
              risk_comb <= "00";
            else
              risk_comb <= "01";
            end if;
          end if;
        else
          if in_reg(10) <= 7782 then
            if in_reg(6) <= 450 then
              risk_comb <= "00";
            else
              risk_comb <= "00";
            end if;
          else
            if in_reg(11) <= 536 then
              risk_comb <= "00";
            else
              risk_comb <= "00";
            end if;
          end if;
        end if;
      else
        if in_reg(9) <= 4014 then
          risk_comb <= "01";
        else
          if in_reg(5) <= 3150 then
            if in_reg(8) <= 9 then
              risk_comb <= "01";
            else
              risk_comb <= "00";
            end if;
          else
            if in_reg(11) <= 253 then
              risk_comb <= "00";
            else
              risk_comb <= "00";
            end if;
          end if;
        end if;
      end if;
    else
      if in_reg(6) <= 4050 then
        if in_reg(3) <= 6033 then
          if in_reg(8) <= 68 then
            if in_reg(6) <= 3250 then
              risk_comb <= "00";
            else
              risk_comb <= "01";
            end if;
          else
            if in_reg(4) <= 2650 then
              risk_comb <= "00";
            else
              risk_comb <= "00";
            end if;
          end if;
        else
          if in_reg(5) <= 2350 then
            risk_comb <= "01";
          else
            if in_reg(9) <= 4771 then
              risk_comb <= "01";
            else
              risk_comb <= "00";
            end if;
          end if;
        end if;
      else
        if in_reg(6) <= 9100 then
          if in_reg(5) <= 7150 then
            if in_reg(7) <= 784 then
              risk_comb <= "01";
            else
              risk_comb <= "01";
            end if;
          else
            if in_reg(2) <= 5914 then
              risk_comb <= "00";
            else
              risk_comb <= "01";
            end if;
          end if;
        else
          if in_reg(5) <= 32900 then
            risk_comb <= "01";
          else
            risk_comb <= "01";
          end if;
        end if;
      end if;
    end if;
  end process tree_eval;

  seq_proc : process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        in_reg   <= (others => (others => '0'));
        risk_reg <= "00";
        done_reg <= '0';
        busy_q   <= '0';
      else
        done_reg <= '0';
        busy_q   <= '0';
        if start = '1' then
          in_reg(0) <= in0;
          in_reg(1) <= in1;
          in_reg(2) <= in2;
          in_reg(3) <= in3;
          in_reg(4) <= in4;
          in_reg(5) <= in5;
          in_reg(6) <= in6;
          in_reg(7) <= in7;
          in_reg(8) <= in8;
          in_reg(9) <= in9;
          in_reg(10) <= in10;
          in_reg(11) <= in11;
          busy_q <= '1';
        end if;
        if busy_q = '1' then
          risk_reg <= risk_comb;
          done_reg <= '1';
        end if;
      end if;
    end if;
  end process seq_proc;
end architecture rtl;

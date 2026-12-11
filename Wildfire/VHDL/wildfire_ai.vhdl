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
        risk  : out unsigned(1 downto 0);
        done  : out std_logic
    );
end entity wildfire_ai;

architecture rtl of wildfire_ai is
    type input_vec_t is array (0 to 5) of unsigned(15 downto 0);
    signal in_reg    : input_vec_t := (others => (others => '0'));
    signal risk_comb : unsigned(1 downto 0) := "00";
    signal risk_reg  : unsigned(1 downto 0) := "00";
    signal done_reg  : std_logic := '0';
    signal busy_q    : std_logic := '0';
begin
    risk <= risk_reg;
    done <= done_reg;

    -- Combinational decision-tree evaluation over captured input registers
    tree_eval : process(in_reg)
    begin
        risk_comb <= "00";
        if in_reg(5) <= 1550 then
            if in_reg(3) <= 199 then
                if in_reg(3) <= 0 then
                    if in_reg(1) <= 7180 then
                        if in_reg(2) <= 300 then
                            risk_comb <= "10";
                        else
                            risk_comb <= "01";
                        end if;
                    else
                        if in_reg(2) <= 128 then
                            risk_comb <= "01";
                        else
                            risk_comb <= "10";
                        end if;
                    end if;
                else
                    if in_reg(1) <= 5791 then
                        if in_reg(3) <= 7 then
                            risk_comb <= "01";
                        else
                            risk_comb <= "10";
                        end if;
                    else
                        if in_reg(3) <= 73 then
                            risk_comb <= "10";
                        else
                            risk_comb <= "01";
                        end if;
                    end if;
                end if;
            else
                if in_reg(1) <= 7621 then
                    if in_reg(1) <= 6744 then
                        if in_reg(2) <= 248 then
                            risk_comb <= "10";
                        else
                            risk_comb <= "01";
                        end if;
                    else
                        if in_reg(3) <= 236 then
                            risk_comb <= "11";
                        else
                            risk_comb <= "01";
                        end if;
                    end if;
                else
                    if in_reg(3) <= 1169 then
                        if in_reg(5) <= 1250 then
                            risk_comb <= "00";
                        else
                            risk_comb <= "10";
                        end if;
                    else
                        if in_reg(1) <= 9041 then
                            risk_comb <= "00";
                        else
                            risk_comb <= "00";
                        end if;
                    end if;
                end if;
            end if;
        else
            if in_reg(5) <= 4050 then
                if in_reg(3) <= 68 then
                    if in_reg(1) <= 4620 then
                        if in_reg(0) <= 9437 then
                            risk_comb <= "11";
                        else
                            risk_comb <= "10";
                        end if;
                    else
                        if in_reg(0) <= 7738 then
                            risk_comb <= "11";
                        else
                            risk_comb <= "10";
                        end if;
                    end if;
                else
                    if in_reg(5) <= 1750 then
                        if in_reg(2) <= 257 then
                            risk_comb <= "01";
                        else
                            risk_comb <= "10";
                        end if;
                    else
                        if in_reg(3) <= 113 then
                            risk_comb <= "10";
                        else
                            risk_comb <= "10";
                        end if;
                    end if;
                end if;
            else
                if in_reg(5) <= 9100 then
                    if in_reg(1) <= 4161 then
                        if in_reg(5) <= 8900 then
                            risk_comb <= "11";
                        else
                            risk_comb <= "10";
                        end if;
                    else
                        if in_reg(1) <= 4342 then
                            risk_comb <= "10";
                        else
                            risk_comb <= "11";
                        end if;
                    end if;
                else
                    if in_reg(3) <= 4 then
                        if in_reg(0) <= 9148 then
                            risk_comb <= "11";
                        else
                            risk_comb <= "11";
                        end if;
                    else
                        if in_reg(3) <= 13 then
                            risk_comb <= "00";
                        else
                            risk_comb <= "11";
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process tree_eval;

    -- Stage 1: capture inputs on start; Stage 2: capture settled risk_comb & pulse done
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
                    busy_q    <= '1';
                end if;

                if busy_q = '1' then
                    risk_reg <= risk_comb;
                    done_reg <= '1';
                end if;
            end if;
        end if;
    end process seq_proc;
end architecture rtl;

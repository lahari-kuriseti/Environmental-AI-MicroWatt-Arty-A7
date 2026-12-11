library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity environmental_ai_peripheral is
    generic (
        ADDR_WIDTH : integer := 8
    );
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        wb_adr_i      : in  std_logic_vector(ADDR_WIDTH - 1 downto 0);
        wb_dat_i      : in  std_logic_vector(31 downto 0);
        wb_dat_o      : out std_logic_vector(31 downto 0);
        wb_we_i       : in  std_logic;
        wb_stb_i      : in  std_logic;
        wb_cyc_i      : in  std_logic;
        wb_ack_o      : out std_logic;
        hazard_sel_o  : out std_logic_vector(1 downto 0);
        start_o       : out std_logic;
        risk_o        : out unsigned(1 downto 0);
        done_o        : out std_logic
    );
end entity environmental_ai_peripheral;

architecture rtl of environmental_ai_peripheral is
    type input_arr_t is array (0 to 5) of unsigned(15 downto 0);

    signal reg_inputs     : input_arr_t := (others => (others => '0'));
    signal reg_hazard_sel : std_logic_vector(1 downto 0) := "10";
    signal reg_done       : std_logic := '0';
    signal reg_result     : unsigned(1 downto 0) := "00";

    signal start_pulse    : std_logic := '0';
    signal core_risk      : unsigned(1 downto 0);
    signal core_done      : std_logic;
    signal wb_ack_reg     : std_logic := '0';
    signal wb_read_data   : std_logic_vector(31 downto 0) := (others => '0');
    signal addr_low       : std_logic_vector(7 downto 0);
begin
    addr_low     <= wb_adr_i(7 downto 0);
    wb_ack_o     <= wb_ack_reg;
    wb_dat_o     <= wb_read_data;
    hazard_sel_o <= reg_hazard_sel;
    start_o      <= start_pulse;
    risk_o       <= reg_result;
    done_o       <= reg_done;

    u_wildfire_core : entity work.wildfire_ai
        port map (
            clk   => clk,
            rst   => rst,
            start => start_pulse,
            in0   => reg_inputs(0),
            in1   => reg_inputs(1),
            in2   => reg_inputs(2),
            in3   => reg_inputs(3),
            in4   => reg_inputs(4),
            in5   => reg_inputs(5),
            risk  => core_risk,
            done  => core_done
        );

    read_mux : process(addr_low, reg_hazard_sel, reg_done, reg_inputs, reg_result)
    begin
        wb_read_data <= (others => '0');
        case addr_low is
            when x"00" =>
                wb_read_data <= (others => '0');
            when x"04" =>
                wb_read_data(0) <= reg_done;
            when x"08" =>
                wb_read_data(1 downto 0) <= reg_hazard_sel;
            when x"10" =>
                wb_read_data(15 downto 0) <= std_logic_vector(reg_inputs(0));
            when x"14" =>
                wb_read_data(15 downto 0) <= std_logic_vector(reg_inputs(1));
            when x"18" =>
                wb_read_data(15 downto 0) <= std_logic_vector(reg_inputs(2));
            when x"1C" =>
                wb_read_data(15 downto 0) <= std_logic_vector(reg_inputs(3));
            when x"20" =>
                wb_read_data(15 downto 0) <= std_logic_vector(reg_inputs(4));
            when x"24" =>
                wb_read_data(15 downto 0) <= std_logic_vector(reg_inputs(5));
            when x"28" =>
                wb_read_data(1 downto 0) <= std_logic_vector(reg_result);
            when others =>
                wb_read_data <= (others => '0');
        end case;
    end process read_mux;

    wb_proc : process(clk)
        variable wb_xfer : boolean;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                reg_inputs     <= (others => (others => '0'));
                reg_hazard_sel <= "10";
                reg_done       <= '0';
                reg_result     <= "00";
                start_pulse    <= '0';
                wb_ack_reg     <= '0';
            else
                start_pulse <= '0';
                wb_ack_reg  <= '0';

                if core_done = '1' then
                    reg_result <= core_risk;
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
                            when x"08" =>
                                reg_hazard_sel <= wb_dat_i(1 downto 0);
                            when x"10" =>
                                reg_inputs(0) <= unsigned(wb_dat_i(15 downto 0));
                            when x"14" =>
                                reg_inputs(1) <= unsigned(wb_dat_i(15 downto 0));
                            when x"18" =>
                                reg_inputs(2) <= unsigned(wb_dat_i(15 downto 0));
                            when x"1C" =>
                                reg_inputs(3) <= unsigned(wb_dat_i(15 downto 0));
                            when x"20" =>
                                reg_inputs(4) <= unsigned(wb_dat_i(15 downto 0));
                            when x"24" =>
                                reg_inputs(5) <= unsigned(wb_dat_i(15 downto 0));
                            when others =>
                                null;
                        end case;
                    end if;
                end if;
            end if;
        end if;
    end process wb_proc;
end architecture rtl;

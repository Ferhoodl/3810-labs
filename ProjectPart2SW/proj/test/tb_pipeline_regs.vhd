library IEEE;
use IEEE.std_logic_1164.all;

entity tb_pipeline_regs is
end tb_pipeline_regs;

architecture testbench of tb_pipeline_regs is

  constant gCLK_HPER : time := 5 ns;
  signal s_CLK : std_logic := '0';
  signal s_reset : std_logic_vector(0 to 3) := "1111";
  signal s_we    : std_logic_vector(0 to 3) := "1111";
  signal s_input : std_logic_vector(31 downto 0) := (others => '0');
  signal s_F_D_PC : std_logic_vector(31 downto 0);
  signal s_F_D_PC4 : std_logic_vector(31 downto 0);
  signal s_F_D_Instruction : std_logic_vector(31 downto 0);
  signal s_D_E_PC : std_logic_vector(31 downto 0);
  signal s_D_E_PC4 : std_logic_vector(31 downto 0);
  signal s_D_E_RdAddress : std_logic_vector(4 downto 0);
  signal s_D_E_Rs1Value : std_logic_vector(31 downto 0);
  signal s_D_E_Rs2Value : std_logic_vector(31 downto 0);
  signal s_D_E_Immediate : std_logic_vector(31 downto 0);
  signal s_D_E_ALUSrcA : std_logic_vector(1 downto 0);
  signal s_D_E_ALUSrcB : std_logic;
  signal s_D_E_ALUControl : std_logic_vector(3 downto 0);
  signal s_D_E_Funct3 : std_logic_vector(2 downto 0);
  signal s_D_E_Branch : std_logic;
  signal s_D_E_Jump : std_logic;
  signal s_D_E_AndLinkReg : std_logic;
  signal s_D_E_MemWrite : std_logic;
  signal s_D_E_MemSize : std_logic_vector(1 downto 0);
  signal s_D_E_LoadUnsigned : std_logic;
  signal s_D_E_RegWrite : std_logic;
  signal s_D_E_MemToReg : std_logic;
  signal s_D_E_AndLink : std_logic;
  signal s_D_E_Halt : std_logic;
  signal s_E_M_PC4 : std_logic_vector(31 downto 0);
  signal s_E_M_RdAddress : std_logic_vector(4 downto 0);
  signal s_E_M_ALUResult : std_logic_vector(31 downto 0);
  signal s_E_M_StoreData : std_logic_vector(31 downto 0);
  signal s_E_M_MemWrite : std_logic;
  signal s_E_M_MemSize : std_logic_vector(1 downto 0);
  signal s_E_M_LoadUnsigned : std_logic;
  signal s_E_M_RegWrite : std_logic;
  signal s_E_M_MemToReg : std_logic;
  signal s_E_M_AndLink : std_logic;
  signal s_E_M_Halt : std_logic;
  signal s_M_W_PC4 : std_logic_vector(31 downto 0);
  signal s_M_W_RdAddress : std_logic_vector(4 downto 0);
  signal s_M_W_ALUResult : std_logic_vector(31 downto 0);
  signal s_M_W_LoadData : std_logic_vector(31 downto 0);
  signal s_M_W_RegWrite : std_logic;
  signal s_M_W_MemToReg : std_logic;
  signal s_M_W_AndLink : std_logic;
  signal s_M_W_Halt : std_logic;
  
begin
  s_CLK <= not s_CLK after gCLK_HPER;

  U_F_D: entity work.F_D_REG
    port map (
      i_CLK => s_CLK,
      i_RST => s_reset(0),
      i_WE => s_we(0),
      i_PC => s_input,
      i_PC4 => s_input,
      i_Instruction => s_input,
      o_PC => s_F_D_PC,
      o_PC4 => s_F_D_PC4,
      o_Instruction => s_F_D_Instruction
    );

  U_D_E: entity work.D_E_REG
    port map (
      i_CLK => s_CLK,
      i_RST => s_reset(1),
      i_WE => s_we(1),
      i_PC => s_F_D_PC,
      i_PC4 => s_F_D_PC4,
      i_RdAddress => s_F_D_Instruction(4 downto 0),
      i_Rs1Value => s_F_D_Instruction,
      i_Rs2Value => s_F_D_Instruction,
      i_Immediate => s_F_D_Instruction,
      i_ALUSrcA => s_F_D_Instruction(1 downto 0),
      i_ALUSrcB => s_F_D_Instruction(0),
      i_ALUControl => s_F_D_Instruction(3 downto 0),
      i_Funct3 => s_F_D_Instruction(2 downto 0),
      i_Branch => s_F_D_Instruction(0),
      i_Jump => s_F_D_Instruction(0),
      i_AndLinkReg => s_F_D_Instruction(0),
      i_MemWrite => s_F_D_Instruction(0),
      i_MemSize => s_F_D_Instruction(1 downto 0),
      i_LoadUnsigned => s_F_D_Instruction(0),
      i_RegWrite => s_F_D_Instruction(0),
      i_MemToReg => s_F_D_Instruction(0),
      i_AndLink => s_F_D_Instruction(0),
      i_Halt => s_F_D_Instruction(0),
      o_PC => s_D_E_PC,
      o_PC4 => s_D_E_PC4,
      o_RdAddress => s_D_E_RdAddress,
      o_Rs1Value => s_D_E_Rs1Value,
      o_Rs2Value => s_D_E_Rs2Value,
      o_Immediate => s_D_E_Immediate,
      o_ALUSrcA => s_D_E_ALUSrcA,
      o_ALUSrcB => s_D_E_ALUSrcB,
      o_ALUControl => s_D_E_ALUControl,
      o_Funct3 => s_D_E_Funct3,
      o_Branch => s_D_E_Branch,
      o_Jump => s_D_E_Jump,
      o_AndLinkReg => s_D_E_AndLinkReg,
      o_MemWrite => s_D_E_MemWrite,
      o_MemSize => s_D_E_MemSize,
      o_LoadUnsigned => s_D_E_LoadUnsigned,
      o_RegWrite => s_D_E_RegWrite,
      o_MemToReg => s_D_E_MemToReg,
      o_AndLink => s_D_E_AndLink,
      o_Halt => s_D_E_Halt
    );

  U_E_M: entity work.E_M_REG
    port map (
      i_CLK => s_CLK,
      i_RST => s_reset(2),
      i_WE => s_we(2),
      i_PC4 => s_D_E_PC4,
      i_RdAddress => s_D_E_RdAddress,
      i_ALUResult => s_D_E_Rs1Value,
      i_StoreData => s_D_E_Rs2Value,
      i_MemWrite => s_D_E_MemWrite,
      i_MemSize => s_D_E_MemSize,
      i_LoadUnsigned => s_D_E_LoadUnsigned,
      i_RegWrite => s_D_E_RegWrite,
      i_MemToReg => s_D_E_MemToReg,
      i_AndLink => s_D_E_AndLink,
      i_Halt => s_D_E_Halt,
      o_PC4 => s_E_M_PC4,
      o_RdAddress => s_E_M_RdAddress,
      o_ALUResult => s_E_M_ALUResult,
      o_StoreData => s_E_M_StoreData,
      o_MemWrite => s_E_M_MemWrite,
      o_MemSize => s_E_M_MemSize,
      o_LoadUnsigned => s_E_M_LoadUnsigned,
      o_RegWrite => s_E_M_RegWrite,
      o_MemToReg => s_E_M_MemToReg,
      o_AndLink => s_E_M_AndLink,
      o_Halt => s_E_M_Halt
    );

  U_M_W: entity work.M_W_REG
    port map (
      i_CLK => s_CLK,
      i_RST => s_reset(3),
      i_WE => s_we(3),
      i_PC4 => s_E_M_PC4,
      i_RdAddress => s_E_M_RdAddress,
      i_ALUResult => s_E_M_ALUResult,
      i_LoadData => s_E_M_StoreData,
      i_RegWrite => s_E_M_RegWrite,
      i_MemToReg => s_E_M_MemToReg,
      i_AndLink => s_E_M_AndLink,
      i_Halt => s_E_M_Halt,
      o_PC4 => s_M_W_PC4,
      o_RdAddress => s_M_W_RdAddress,
      o_ALUResult => s_M_W_ALUResult,
      o_LoadData => s_M_W_LoadData,
      o_RegWrite => s_M_W_RegWrite,
      o_MemToReg => s_M_W_MemToReg,
      o_AndLink => s_M_W_AndLink,
      o_Halt => s_M_W_Halt
    );

  stimulus: process
  begin
    -- Reset all registers
    wait for 10 ns;
    s_reset <= "0000";

    -- Insert a new value every cycle
    s_input <= x"00000001";
    wait for 10 ns;
    s_input <= x"00000002";
    wait for 10 ns;
    s_input <= x"00000003";
    wait for 10 ns;
    s_input <= x"00000004";
    wait for 10 ns;
    s_input <= x"00000005";
    wait for 10 ns;
    s_input <= x"00000006";
    wait for 10 ns;
    s_input <= x"00000007";
    wait for 10 ns;
    s_input <= x"00000008";
    wait for 10 ns;

    -- Stall IF/ID
    s_we <= "0111";
    s_input <= x"00000009";
    wait for 10 ns;
    s_we <= "1111";
    s_input <= x"0000000A";
    wait for 10 ns;

    -- Stall ID/EX
    s_we <= "1011";
    s_input <= x"0000000B";
    wait for 10 ns;
    s_we <= "1111";
    s_input <= x"0000000C";
    wait for 10 ns;

    -- Stall EX/MEM
    s_we <= "1101";
    s_input <= x"0000000D";
    wait for 10 ns;
    s_we <= "1111";
    s_input <= x"0000000E";
    wait for 10 ns;

    -- Stall MEM/WB
    s_we <= "1110";
    s_input <= x"0000000F";
    wait for 10 ns;
    s_we <= "1111";
    s_input <= x"00000010";
    wait for 10 ns;

    -- Flush IF/ID
    s_reset <= "1000";
    s_input <= x"00000011";
    wait for 10 ns;
    s_reset <= "0000";
    s_input <= x"00000012";
    wait for 10 ns;

    -- Flush ID/EX
    s_reset <= "0100";
    s_input <= x"00000013";
    wait for 10 ns;
    s_reset <= "0000";
    s_input <= x"00000014";
    wait for 10 ns;

    -- Flush EX/MEM
    s_reset <= "0010";
    s_input <= x"00000015";
    wait for 10 ns;
    s_reset <= "0000";
    s_input <= x"00000016";
    wait for 10 ns;

    -- Flush MEM/WB
    s_reset <= "0001";
    s_input <= x"00000017";
    wait for 10 ns;
    s_reset <= "0000";
    s_input <= x"00000018";
    wait for 10 ns;

    wait for 40 ns;
    wait;
  end process;
end testbench;

-------------------------------------------------------------------------
-- Henry Duwe
-- Department of Electrical and Computer Engineering
-- Iowa State University
-------------------------------------------------------------------------


-- RISCV_Processor.vhd
-------------------------------------------------------------------------
-- DESCRIPTION: This file contains a skeleton of a RISCV_Processor  
-- implementation.

-- 01/29/2019 by H3::Design created.
-- 04/10/2025 by AP::Coverted to RISC-V.
-- 02/19/2026 by H3::Renamed PC and handled OVFL
-------------------------------------------------------------------------


library IEEE;
use IEEE.std_logic_1164.all;

library work;
use work.RISCV_types.all;

entity RISCV_Processor is
  generic(N : integer := DATA_WIDTH);
  port(iCLK            : in std_logic;
       iRST            : in std_logic;
       iInstLd         : in std_logic;
       iInstAddr       : in std_logic_vector(N-1 downto 0);
       iInstExt        : in std_logic_vector(N-1 downto 0);
       oALUOut         : out std_logic_vector(N-1 downto 0)); -- TODO: Hook this up to the output of the ALU. It is important for synthesis that you have this output that can effectively be impacted by all other components so they are not optimized away.

end  RISCV_Processor;


architecture structure of RISCV_Processor is

  -- Required data memory signals
  signal s_DMemWr       : std_logic; -- TODO: use this signal as the final active high data memory write enable signal
  signal s_DMemAddr     : std_logic_vector(N-1 downto 0); -- TODO: use this signal as the final data memory address input
  signal s_DMemData     : std_logic_vector(N-1 downto 0); -- TODO: use this signal as the final data memory data input
  signal s_DMemBE       : std_logic_vector(3 downto 0); -- TODO: enable the addressed byte for SB, halfword for SH, or all bytes for SW
  signal s_DMemOut      : std_logic_vector(N-1 downto 0); -- TODO: use this signal as the data memory output
 
  -- Required register file signals 
  signal s_RegWr        : std_logic; -- TODO: use this signal as the final active high write enable input to the register file
  signal s_RegWrAddr    : std_logic_vector(4 downto 0); -- TODO: use this signal as the final destination register address input
  signal s_RegWrData    : std_logic_vector(N-1 downto 0); -- TODO: use this signal as the final data memory data input

  -- Required instruction memory signals
  signal s_IMemAddr     : std_logic_vector(N-1 downto 0); -- Do not assign this signal, assign to s_PC instead
  signal s_PC : std_logic_vector(N-1 downto 0); -- TODO: use this signal as your intended final instruction memory address input.
  signal s_Inst         : std_logic_vector(N-1 downto 0); -- TODO: use this signal as the instruction signal 

  -- Required halt signal -- for simulation
  signal s_Halt         : std_logic;  -- TODO: this signal indicates to the simulation that intended program execution has completed. (Use WFI with Opcode: 111 0011 func3: 000 and func12: 000100000101 -- func12 is imm field from I-format)

  -- Required overflow signal -- for overflow exception detection
  signal s_Ovfl         : std_logic;  -- this signal indicates an overflow exception would have been initiated

    -- TODO: You may add any additional signals or components your implementation 
  --       requires below this comment

  component reg
    generic(N : integer := 32;
            RESET_VALUE : integer := 0);
    port(i_CLK        : in std_logic;     -- Clock input
         i_RST        : in std_logic;     -- Reset input
         i_WE         : in std_logic;     -- Write enable input
         i_D          : in std_logic_vector(N-1 downto 0);     -- Data value input
         o_Q          : out std_logic_vector(N-1 downto 0));   -- Data value output
  end component;

  signal s_HaltPendingD, s_HaltDoneD : std_logic;
  signal s_FDValidD, s_DEValidD, s_FDValidWE : std_logic;
  signal s_Rs1AddrD, s_Rs2AddrD : std_logic_vector(4 downto 0);

  component add_sub is
    generic(N : integer := 32); -- Generic of type integer for input/output data width. Default value is 32.
    port(i_A         : in std_logic_vector(N-1 downto 0);
         i_B         : in std_logic_vector(N-1 downto 0);
         i_C         : in std_logic;
         o_S         : out std_logic_vector(N-1 downto 0);
         o_C         : out std_logic);
  end component;

    component pc is
    generic(N : integer := 32); -- Generic of type integer for input/output data width. Default value is 32.
    port(i_CLK        : in std_logic;     -- Clock input
         i_RST        : in std_logic;     -- Reset input
         i_WE         : in std_logic;     -- Write enable input
         i_D          : in std_logic_vector(N-1 downto 0);     -- Data value input
         o_Q          : out std_logic_vector(N-1 downto 0));   -- Data value output
  end component;

component control is
    port(i_opcode        : in  std_logic_vector(6 downto 0);
         i_func3         : in  std_logic_vector(2 downto 0);
         i_func7         : in  std_logic_vector(6 downto 0);
         o_RegWrite      : out std_logic;
         o_MemWrite      : out std_logic;
         o_ALUSrcA       : out std_logic_vector(1 downto 0);
         o_ALUSrcB       : out std_logic;
         o_MemToReg      : out std_logic;
         o_Branch        : out std_logic;
         o_Jump          : out std_logic;
         o_AndLink       : out std_logic;
         o_AndLinkReg    : out std_logic; -- added
         o_ImmediateType : out std_logic_vector(2 downto 0);
         o_MemSize       : out std_logic_vector(1 downto 0);
         o_LoadUnsigned  : out std_logic;
         o_ALUControl    : out std_logic_vector(3 downto 0));
  end component;

  component store_align is
    port(i_Data       : in  std_logic_vector(31 downto 0);
         i_Address    : in  std_logic_vector(1 downto 0);
         i_Size       : in  std_logic_vector(1 downto 0);
         o_Data       : out std_logic_vector(31 downto 0);
         o_ByteEnable : out std_logic_vector(3 downto 0));
  end component;

  component load_extend is
    port(i_Data     : in  std_logic_vector(31 downto 0);
         i_Address  : in  std_logic_vector(1 downto 0);
         i_Size     : in  std_logic_vector(1 downto 0);
         i_Unsigned : in  std_logic;
         o_Data     : out std_logic_vector(31 downto 0));
  end component;

  component alu is
    generic(N : integer := 32);
    port(i_A          : in  std_logic_vector(N-1 downto 0);
         i_B          : in  std_logic_vector(N-1 downto 0);
         i_ALUControl : in  std_logic_vector(3 downto 0);
         o_Result     : out std_logic_vector(N-1 downto 0);
         o_Zero       : out std_logic;
         o_CarryOut   : out std_logic;
         o_LT         : out std_logic;
         o_LTU        : out std_logic);
  end component;

  component reg_file
    generic(N : integer := 32);
    port(i_CLK       : in std_logic;                            -- Clock input
         i_RST       : in std_logic;
         i_W_VAL     : in std_logic_vector(31 downto 0);        -- 32-bit write value
         i_W_ADDR    : in std_logic_vector(4 downto 0);         -- 5-bit write address
         i_W_EN      : in std_logic;                            -- line for write enable
         i_R_ADDR_A  : in std_logic_vector(4 downto 0);         -- 5-bit read address A
         i_R_ADDR_B  : in std_logic_vector(4 downto 0);         -- 5-bit read address B
         o_R_VAL_A   : out std_logic_vector(31 downto 0);       -- 32-bit read value A
         o_R_VAL_B   : out std_logic_vector(31 downto 0));      -- 32-bit read value B
  end component;

  component mem is
    generic(ADDR_WIDTH : integer;
            DATA_WIDTH : integer);
    port(
          clk          : in std_logic;
          addr         : in std_logic_vector((ADDR_WIDTH-1) downto 0);
          data         : in std_logic_vector((DATA_WIDTH-1) downto 0);
          be           : in std_logic_vector(3 downto 0);
          we           : in std_logic := '1';
          q            : out std_logic_vector((DATA_WIDTH -1) downto 0));
    end component;
    
component barrelShifter is
  port(i_Data         : in std_logic_vector(31 downto 0);
       i_Shift         : in std_logic_vector(4 downto 0);
       i_arith         : in std_logic; -- 0 for SRL, 1 for SRA
       i_Dir         : in std_logic; -- 0 for right, 1 for left
       o_Shifted        : out std_logic_vector(31 downto 0)
       );
end component;
    
  component mux2t1_N
    generic(N : integer := 32); -- Generic of type integer for input/output data width. Default value is 32
    port(i_S          : in std_logic;
         i_D0         : in std_logic_vector(N-1 downto 0);
         i_D1         : in std_logic_vector(N-1 downto 0);
         o_O          : out std_logic_vector(N-1 downto 0));
  end component;

  component Data_Hazard_Detect is
  port(
      ID_rs1, ID_rs2 : in STD_LOGIC_VECTOR(4 downto 0);
      ID_Uses_rs1, ID_Uses_rs2 : in STD_LOGIC;
      EX_rs1, EX_rs2, EX_rd : in STD_LOGIC_VECTOR(4 downto 0);
      EX_RegWrite, EX_MemToReg : in STD_LOGIC;
      MEM_rd : in STD_LOGIC_VECTOR(4 downto 0);
      MEM_RegWrite, MEM_MemToReg : in STD_LOGIC;
      WB_rd : in STD_LOGIC_VECTOR(4 downto 0);
      WB_RegWrite : in STD_LOGIC;
      o_ForwardA, o_ForwardB : out STD_LOGIC_VECTOR(1 downto 0);
      o_stall : out STD_LOGIC
  );
  end component;

  component zero_appender
      port(Z_APP_IN     : in std_logic_vector(19 downto 0);
           Z_APP_OUT    : out std_logic_vector(31 downto 0));
  end component;

  component sign_extender
      port(S_EXT_IN     : in std_logic_vector(11 downto 0);
           S_EXT_OUT    : out std_logic_vector(31 downto 0));
  end component;

  component adder_N
      port(i_A         : in std_logic_vector(N-1 downto 0);
       i_B             : in std_logic_vector(N-1 downto 0);
       i_C             : in std_logic;
       o_S             : out std_logic_vector(N-1 downto 0);
       o_C             : out std_logic);
  end component;

  component andg2
    port(i_A          : in std_logic;
         i_B          : in std_logic;
         o_F          : out std_logic);
  end component;
  
  component org2
    port(i_A          : in std_logic;
         i_B          : in std_logic;
         o_F          : out std_logic);
  end component;

  component F_D_REG is
    port(i_CLK         : in  std_logic;
         i_RST         : in  std_logic;
         i_WE          : in  std_logic;
         i_Flush       : in  std_logic;
         i_PC          : in  std_logic_vector(31 downto 0);
         i_PC4         : in  std_logic_vector(31 downto 0);
         i_Instruction : in  std_logic_vector(31 downto 0);
         o_PC          : out std_logic_vector(31 downto 0);
         o_PC4         : out std_logic_vector(31 downto 0);
         o_Instruction : out std_logic_vector(31 downto 0));
  end component;

  component D_E_REG is
    port(i_CLK          : in  std_logic;
         i_RST          : in  std_logic;
         i_WE           : in  std_logic;
         i_Flush        : in  std_logic;
         i_PC           : in  std_logic_vector(31 downto 0);
         i_PC4          : in  std_logic_vector(31 downto 0);
         i_RdAddress    : in  std_logic_vector(4 downto 0);
         i_Rs1Value     : in  std_logic_vector(31 downto 0);
         i_Rs2Value     : in  std_logic_vector(31 downto 0);
         i_Immediate    : in  std_logic_vector(31 downto 0);
         i_ALUSrcA      : in  std_logic_vector(1 downto 0);
         i_ALUSrcB      : in  std_logic;
         i_ALUControl   : in  std_logic_vector(3 downto 0);
         i_Funct3       : in  std_logic_vector(2 downto 0);
         i_Branch       : in  std_logic;
         i_Jump         : in  std_logic;
         i_AndLinkReg   : in  std_logic;
         i_MemWrite     : in  std_logic;
         i_MemSize      : in  std_logic_vector(1 downto 0);
         i_LoadUnsigned : in  std_logic;
         i_RegWrite     : in  std_logic;
         i_MemToReg     : in  std_logic;
         i_AndLink      : in  std_logic;
         i_Halt         : in  std_logic;
         o_PC           : out std_logic_vector(31 downto 0);
         o_PC4          : out std_logic_vector(31 downto 0);
         o_RdAddress    : out std_logic_vector(4 downto 0);
         o_Rs1Value     : out std_logic_vector(31 downto 0);
         o_Rs2Value     : out std_logic_vector(31 downto 0);
         o_Immediate    : out std_logic_vector(31 downto 0);
         o_ALUSrcA      : out std_logic_vector(1 downto 0);
         o_ALUSrcB      : out std_logic;
         o_ALUControl   : out std_logic_vector(3 downto 0);
         o_Funct3       : out std_logic_vector(2 downto 0);
         o_Branch       : out std_logic;
         o_Jump         : out std_logic;
         o_AndLinkReg   : out std_logic;
         o_MemWrite     : out std_logic;
         o_MemSize      : out std_logic_vector(1 downto 0);
         o_LoadUnsigned : out std_logic;
         o_RegWrite     : out std_logic;
         o_MemToReg     : out std_logic;
         o_AndLink      : out std_logic;
         o_Halt         : out std_logic);
  end component;

  component E_M_REG is
    port(i_CLK          : in  std_logic;
         i_RST          : in  std_logic;
         i_WE           : in  std_logic;
         i_Flush        : in  std_logic;
         i_PC4          : in  std_logic_vector(31 downto 0);
         i_RdAddress    : in  std_logic_vector(4 downto 0);
         i_ALUResult    : in  std_logic_vector(31 downto 0);
         i_StoreData    : in  std_logic_vector(31 downto 0);
         i_MemWrite     : in  std_logic;
         i_MemSize      : in  std_logic_vector(1 downto 0);
         i_LoadUnsigned : in  std_logic;
         i_RegWrite     : in  std_logic;
         i_MemToReg     : in  std_logic;
         i_AndLink      : in  std_logic;
         i_Halt         : in  std_logic;
         o_PC4          : out std_logic_vector(31 downto 0);
         o_RdAddress    : out std_logic_vector(4 downto 0);
         o_ALUResult    : out std_logic_vector(31 downto 0);
         o_StoreData    : out std_logic_vector(31 downto 0);
         o_MemWrite     : out std_logic;
         o_MemSize      : out std_logic_vector(1 downto 0);
         o_LoadUnsigned : out std_logic;
         o_RegWrite     : out std_logic;
         o_MemToReg     : out std_logic;
         o_AndLink      : out std_logic;
         o_Halt         : out std_logic);
  end component;

  component M_W_REG is
    port(i_CLK       : in  std_logic;
         i_RST       : in  std_logic;
         i_WE        : in  std_logic;
         i_Flush     : in  std_logic;
         i_PC4       : in  std_logic_vector(31 downto 0);
         i_RdAddress : in  std_logic_vector(4 downto 0);
         i_ALUResult : in  std_logic_vector(31 downto 0);
         i_LoadData  : in  std_logic_vector(31 downto 0);
         i_RegWrite  : in  std_logic;
         i_MemToReg  : in  std_logic;
         i_AndLink   : in  std_logic;
         i_Halt      : in  std_logic;
         o_PC4       : out std_logic_vector(31 downto 0);
         o_RdAddress : out std_logic_vector(4 downto 0);
         o_ALUResult : out std_logic_vector(31 downto 0);
         o_LoadData  : out std_logic_vector(31 downto 0);
         o_RegWrite  : out std_logic;
         o_MemToReg  : out std_logic;
         o_AndLink   : out std_logic;
         o_Halt      : out std_logic);
  end component;

  signal d_PC : std_logic_vector(31 downto 0);
  signal d_PC4 : std_logic_vector(31 downto 0);
  signal d_Inst : std_logic_vector(31 downto 0);
  signal d_RegWrite : std_logic;
  signal d_MemWrite : std_logic;
  signal d_Halt : std_logic;
  -- Exception unit interface and pipeline occupancy
  signal d_InstructionValid, e_InstructionValid, m_InstructionValid, w_InstructionValid : std_logic;
  signal s_ExceptionRequest, s_ExceptionAccept, s_DrainComplete : std_logic;
  signal s_ExceptionBlock, s_ExceptionPending, s_ExceptionDone : std_logic;
  signal s_ExceptionPC : std_logic_vector(31 downto 0);
  signal s_ExceptionCause : std_logic_vector(3 downto 0);
  signal w_Halt : std_logic;
  signal s_HaltAccept, s_HaltPending, s_HaltDone : std_logic;
  signal w_RegWriteRaw : std_logic;
  signal e_RegWriteValid, m_RegWriteValid : std_logic;
  signal s_InstToDecode : std_logic_vector(31 downto 0); -- Send a NOP to IF/ID after a fault.
  signal d_RegWriteSafe : std_logic; -- Block register writes from the faulting instruction.
  signal d_MemWriteSafe : std_logic; -- Block memory writes from the faulting instruction.
  signal d_BranchSafe   : std_logic; -- Block branch changes after a fault.
  signal d_JumpSafe     : std_logic; -- Block jumps after a fault.
  signal d_HaltSafe     : std_logic; -- Keep a fault separate from the WFI halt.
  signal e_PC : std_logic_vector(31 downto 0);
  signal e_PC4 : std_logic_vector(31 downto 0);
  signal e_Rs1 : std_logic_vector(31 downto 0);
  signal e_Rs2 : std_logic_vector(31 downto 0);
  signal e_Immediate : std_logic_vector(31 downto 0);
  signal e_Rd : std_logic_vector(4 downto 0);
  signal e_ALUSrcA : std_logic_vector(1 downto 0);
  signal e_MemSize : std_logic_vector(1 downto 0);
  signal e_ALUControl : std_logic_vector(3 downto 0);
  signal e_Funct3 : std_logic_vector(2 downto 0);
  signal e_Branch : std_logic;
  signal e_Jump : std_logic;
  signal e_AndLinkReg : std_logic;
  signal e_ALUSrcB : std_logic;
  signal e_MemWrite : std_logic;
  signal e_LoadUnsigned : std_logic;
  signal e_RegWrite : std_logic;
  signal e_MemToReg : std_logic;
  signal e_AndLink : std_logic;
  signal e_Halt : std_logic;
  signal m_PC4 : std_logic_vector(31 downto 0);
  signal m_ALUResult : std_logic_vector(31 downto 0);
  signal m_StoreData : std_logic_vector(31 downto 0);
  signal m_Rd : std_logic_vector(4 downto 0);
  signal m_MemSize : std_logic_vector(1 downto 0);
  signal m_MemWrite : std_logic;
  signal m_LoadUnsigned : std_logic;
  signal m_RegWrite : std_logic;
  signal m_MemToReg : std_logic;
  signal m_AndLink : std_logic;
  signal m_Halt : std_logic;
  signal w_PC4 : std_logic_vector(31 downto 0);
  signal w_ALUResult : std_logic_vector(31 downto 0);
  signal w_LoadData : std_logic_vector(31 downto 0);
  signal w_MemToReg : std_logic;
  signal w_AndLink : std_logic;
  signal s_DataHazardStall : std_logic;
  signal s_Redirect : std_logic;
  signal s_PCWrite : std_logic;
  signal s_FDWrite : std_logic;
  signal s_FDFlush : std_logic;
  signal s_DEFlush : std_logic;
  signal e_Rs1Addr, e_Rs2Addr : std_logic_vector(4 downto 0);
  signal s_ForwardA, s_ForwardB : std_logic_vector(1 downto 0);
  signal s_ForwardedA, s_ForwardedB : std_logic_vector(31 downto 0);
  signal s_MEM_ForwardData : std_logic_vector(31 downto 0);
  signal s_ID_Uses_rs1 : std_logic;
  signal s_ID_Uses_rs2 : std_logic;

  signal MID_ALUMUX_OUT           : std_logic_vector(31 downto 0);
  signal MID_ADDSUB_OUT           : std_logic_vector(31 downto 0);
  signal MID_BOTMUX_OUT           : std_logic_vector(31 downto 0);
  -- Bypassed values
  signal MID_REG_A_OUT            : std_logic_vector(31 downto 0);
  signal MID_REG_B_OUT            : std_logic_vector(31 downto 0);
  
  signal MID_REGMUX_OUT           : std_logic_vector(31 downto 0);
  signal MID_MEM_OUT              : std_logic_vector(31 downto 0);
  signal MID_PC_NEXT              : std_logic_vector(31 downto 0);
  signal MID_PC_NEXT_4            : std_logic_vector(31 downto 0);
  signal MID_PC_JUMP_REG          : std_logic_vector(31 downto 0);
  signal MID_PC_AND               : std_logic;
  signal MID_IMMEDIATE_FULL       : std_logic_vector(31 downto 0);
  signal MID_PC_MUX_SEL           : std_logic;
  signal MID_ALUSRCA              : std_logic_vector(1 downto 0);
  signal MID_ALUSRCB              : std_logic;
  signal MID_MEMTOREG             : std_logic;
  signal MID_MEMWRITE             : std_logic;
  signal MID_CONTROL_BRANCH       : std_logic;
  signal MID_CONTROL_JUMP         : std_logic;
  signal MID_CONTROL_ANDLINK      : std_logic;
  signal MID_CONTROL_ANDLINKREG   : std_logic;
  signal MID_CONTROL_IMMTYPE      : std_logic_vector(2 downto 0);
  signal MID_CONTROL_ALUCONTROL   : std_logic_vector(3 downto 0);
  signal MID_ALU_ZERO             : std_logic;
  signal MID_ALU_LT               : std_logic;
  signal MID_ALU_LTU              : std_logic;
  signal MID_BRANCH_COND          : std_logic;
  signal MID_BRANCH_TAKEN         : std_logic;
  signal MID_ALU_A_IN             : std_logic_vector(31 downto 0);
  signal MID_PC_BASE              : std_logic_vector(31 downto 0);
  signal MID_JALR_SEL             : std_logic;
  signal MID_CONTROL_MEMSIZE      : std_logic_vector(1 downto 0);
  signal MID_CONTROL_LOADUNSIGNED : std_logic;
  signal MID_STORE_DATA           : std_logic_vector(31 downto 0);
  -- signal MID_STORE_BYTEENABLE     : std_logic_vector(3 downto 0);
  signal MID_LOAD_DATA            : std_logic_vector(31 downto 0);


begin
  -- Is the intr in Decode using rs1?
  s_ID_Uses_rs1 <= '1' when
      d_Inst(6 downto 0) = "0110011" or  -- R-type
      d_Inst(6 downto 0) = "0010011" or  -- I-type ALU
      d_Inst(6 downto 0) = "0000011" or  -- Loads
      d_Inst(6 downto 0) = "0100011" or  -- Stores
      d_Inst(6 downto 0) = "1100011" or  -- Branches
      d_Inst(6 downto 0) = "1100111"     -- JALR
      else '0';

  -- Is the intr in Decode using rs2?
  s_ID_Uses_rs2 <= '1' when
      d_Inst(6 downto 0) = "0110011" or  -- R-type
      d_Inst(6 downto 0) = "0100011" or  -- Stores
      d_Inst(6 downto 0) = "1100011"     -- Branches
      else '0';

    DATA_HAZARD_UNIT: Data_Hazard_Detect
    port map(
        ID_rs1       => d_Inst(19 downto 15),
        ID_rs2       => d_Inst(24 downto 20),
        ID_Uses_rs1  => s_ID_Uses_rs1,
        ID_Uses_rs2  => s_ID_Uses_rs2,

        EX_rs1       => e_Rs1Addr,
        EX_rs2       => e_Rs2Addr,
        EX_rd        => e_Rd,
        EX_RegWrite  => e_RegWriteValid,
        EX_MemToReg  => e_MemToReg,

        MEM_rd       => m_Rd,
        MEM_RegWrite => m_RegWriteValid,
        MEM_MemToReg => m_MemToReg,

        WB_rd        => s_RegWrAddr,
        WB_RegWrite  => s_RegWr,

        o_ForwardA   => s_ForwardA,
        o_ForwardB   => s_ForwardB,
        o_stall      => s_DataHazardStall
    );

  s_Ovfl <= '0'; -- RISC-V does not have hardware overflow detection.

  -- Older redirects take priority over decode exceptions and WFI.
  s_Redirect <= MID_PC_MUX_SEL and e_InstructionValid and not s_HaltDone;
  s_HaltAccept <= d_Halt and d_InstructionValid and not
                  (s_Redirect or s_DataHazardStall or s_ExceptionBlock or s_HaltPending or iRST);
  s_PCWrite <= s_Redirect or not (s_ExceptionBlock or s_DataHazardStall or s_HaltAccept or s_HaltPending);
  s_FDWrite <= s_Redirect or s_ExceptionBlock or s_HaltAccept or s_HaltPending or not s_DataHazardStall;
  s_FDFlush <= s_Redirect or s_ExceptionBlock or s_HaltAccept or s_HaltPending;
  -- WFI itself enters EX on acceptance; only younger instructions are flushed.
  s_DEFlush <= s_Redirect or s_ExceptionBlock or s_DataHazardStall or s_HaltPending or not d_InstructionValid;

  s_ExceptionAccept <= not (s_Redirect or s_DataHazardStall or s_HaltPending or iRST);
  s_DrainComplete <= not (e_InstructionValid or m_InstructionValid or w_InstructionValid);

  s_HaltPendingD <= s_HaltPending or s_HaltAccept;
  s_HaltDoneD <= s_HaltDone or (s_HaltPending and w_InstructionValid and w_Halt);
  HALT_PENDING_REG: reg
    generic map(N => 1, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => (0 => s_HaltPendingD), o_Q(0) => s_HaltPending);
  HALT_DONE_REG: reg
    generic map(N => 1, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => (0 => s_HaltDoneD), o_Q(0) => s_HaltDone);

  EXCEPTION_UNIT: entity work.ExceptionUnit
    port map(i_CLK => iCLK, i_RST => iRST,
             i_Instruction => d_Inst, i_PC => d_PC,
             i_Valid => d_InstructionValid,
             i_Accept => s_ExceptionAccept,
             i_DrainComplete => s_DrainComplete,
             o_ExceptionRequest => s_ExceptionRequest,
             o_ExceptionBlock => s_ExceptionBlock,
             o_ExceptionPending => s_ExceptionPending,
             o_ExceptionDone => s_ExceptionDone,
             o_ExceptionPC => s_ExceptionPC,
             o_ExceptionCause => s_ExceptionCause);

  s_Halt <= s_HaltDone or s_ExceptionDone;

  -- Send NOPs to IF/ID so younger instructions cannot run.
  s_InstToDecode <= x"00000013" when s_ExceptionBlock = '1' else s_Inst;

  -- Disable the faulting instruction's side effects in ID/EX.
  d_RegWriteSafe <= d_RegWrite and d_InstructionValid and not (s_ExceptionBlock or s_HaltPending or s_HaltAccept); -- Prevent a register write after a fault.
  d_MemWriteSafe <= d_MemWrite and d_InstructionValid and not (s_ExceptionBlock or s_HaltPending or s_HaltAccept); -- Prevent a store after a fault.
  d_BranchSafe   <= MID_CONTROL_BRANCH and d_InstructionValid and not (s_ExceptionBlock or s_HaltPending or s_HaltAccept); -- Prevent a branch after a fault.
  d_JumpSafe     <= MID_CONTROL_JUMP and d_InstructionValid and not (s_ExceptionBlock or s_HaltPending or s_HaltAccept); -- Prevent a jump after a fault.
  d_HaltSafe     <= s_HaltAccept; -- Keep WFI halt disabled on a fault.

  -- Track occupancy using the same hold and flush controls as the pipeline.
  s_FDValidD <= not s_FDFlush;
  s_FDValidWE <= s_FDFlush or s_FDWrite;
  s_DEValidD <= d_InstructionValid and not s_DEFlush;
  FD_VALID_REG: reg
    generic map(N => 1, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => s_FDValidWE,
             i_D => (0 => s_FDValidD), o_Q(0) => d_InstructionValid);
  DE_VALID_REG: reg
    generic map(N => 1, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => (0 => s_DEValidD), o_Q(0) => e_InstructionValid);
  EM_VALID_REG: reg
    generic map(N => 1, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => (0 => e_InstructionValid), o_Q(0) => m_InstructionValid);
  MW_VALID_REG: reg
    generic map(N => 1, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => (0 => m_InstructionValid), o_Q(0) => w_InstructionValid);


  -- TODO: This is required to be your final input to your instruction memory. This provides a feasible method to externally load the memory module which means that the synthesis tool must assume it knows nothing about the values stored in the instruction memory. If this is not included, much, if not all of the design is optimized out because the synthesis tool will believe the memory to be all zeros.
  with iInstLd select
    s_IMemAddr <= s_PC when '0',
      iInstAddr when others;


  IMem: mem
    generic map(ADDR_WIDTH => ADDR_WIDTH,
                DATA_WIDTH => N)
    port map(clk  => iCLK,
             addr => s_IMemAddr(11 downto 2),
             data => iInstExt,
             be   => "1111",
             we   => iInstLd,
             q    => s_Inst);
  
  DMem: mem
    generic map(ADDR_WIDTH => ADDR_WIDTH,
                DATA_WIDTH => N)
    port map(clk  => iCLK,
             addr => s_DMemAddr(11 downto 2),
             data => s_DMemData,
             be   => s_DMemBE,
             we   => s_DMemWr,
             q    => s_DMemOut);

  -- Feed NOPs into IF/ID while an exception blocks new instructions.
  FETCH_DECODE: F_D_REG
    port map(i_CLK => iCLK, i_RST => iRST,
             i_WE => s_FDWrite, i_Flush => s_FDFlush,
             i_PC => s_PC, i_PC4 => MID_PC_NEXT_4, i_Instruction => s_InstToDecode,
             o_PC => d_PC, o_PC4 => d_PC4, o_Instruction => d_Inst);

  -- Use protected controls so the faulting/younger instructions cannot commit.
  DECODE_EXECUTE: D_E_REG
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1', i_Flush => s_DEFlush,
             i_PC => d_PC, i_PC4 => d_PC4, i_RdAddress => d_Inst(11 downto 7),
             i_Rs1Value => MID_REG_A_OUT, i_Rs2Value => MID_REG_B_OUT,
             i_Immediate => MID_IMMEDIATE_FULL, i_ALUSrcA => MID_ALUSRCA,
             i_ALUSrcB => MID_ALUSRCB, i_ALUControl => MID_CONTROL_ALUCONTROL,
             i_Funct3 => d_Inst(14 downto 12), i_Branch => d_BranchSafe,
             i_Jump => d_JumpSafe, i_AndLinkReg => MID_CONTROL_ANDLINKREG,
             i_MemWrite => d_MemWriteSafe, i_MemSize => MID_CONTROL_MEMSIZE,
             i_LoadUnsigned => MID_CONTROL_LOADUNSIGNED, i_RegWrite => d_RegWriteSafe,
             i_MemToReg => MID_MEMTOREG, i_AndLink => MID_CONTROL_ANDLINK,
             i_Halt => d_HaltSafe,
             o_PC => e_PC, o_PC4 => e_PC4, o_RdAddress => e_Rd,
             o_Rs1Value => e_Rs1, o_Rs2Value => e_Rs2, o_Immediate => e_Immediate,
             o_ALUSrcA => e_ALUSrcA, o_ALUSrcB => e_ALUSrcB,
             o_ALUControl => e_ALUControl, o_Funct3 => e_Funct3,
             o_Branch => e_Branch, o_Jump => e_Jump, o_AndLinkReg => e_AndLinkReg,
             o_MemWrite => e_MemWrite,
             o_MemSize => e_MemSize, o_LoadUnsigned => e_LoadUnsigned,
             o_RegWrite => e_RegWrite, o_MemToReg => e_MemToReg,
             o_AndLink => e_AndLink, o_Halt => e_Halt);

  s_Rs1AddrD <= "00000" when s_DEFlush = '1' else d_Inst(19 downto 15);
  s_Rs2AddrD <= "00000" when s_DEFlush = '1' else d_Inst(24 downto 20);
  EX_RS1_ADDR_REG: reg
    generic map(N => 5, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => s_Rs1AddrD, o_Q => e_Rs1Addr);
  EX_RS2_ADDR_REG: reg
    generic map(N => 5, RESET_VALUE => 0)
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1',
             i_D => s_Rs2AddrD, o_Q => e_Rs2Addr);

  -- Match the existing AND_LINK_MUX writeback selection.
  MEM_FORWARD_MUX: mux2t1_N
    generic map(N => N)
    port map(i_S => m_AndLink, i_D0 => m_PC4,
             i_D1 => m_ALUResult, o_O => s_MEM_ForwardData);

  with s_ForwardA select
    s_ForwardedA <= s_MEM_ForwardData when "10",
                    s_RegWrData when "01",
                    e_Rs1 when others;

  with s_ForwardB select
    s_ForwardedB <= s_MEM_ForwardData when "10",
                    s_RegWrData when "01",
                    e_Rs2 when others;

  EXECUTE_MEMORY: E_M_REG
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1', i_Flush => '0',
             i_PC4 => e_PC4, i_RdAddress => e_Rd,
             i_ALUResult => MID_ADDSUB_OUT, i_StoreData => s_ForwardedB,
             i_MemWrite => e_MemWrite, i_MemSize => e_MemSize,
             i_LoadUnsigned => e_LoadUnsigned, i_RegWrite => e_RegWrite,
             i_MemToReg => e_MemToReg, i_AndLink => e_AndLink, i_Halt => e_Halt,
             o_PC4 => m_PC4, o_RdAddress => m_Rd,
             o_ALUResult => m_ALUResult, o_StoreData => m_StoreData,
             o_MemWrite => m_MemWrite, o_MemSize => m_MemSize,
             o_LoadUnsigned => m_LoadUnsigned, o_RegWrite => m_RegWrite,
             o_MemToReg => m_MemToReg, o_AndLink => m_AndLink, o_Halt => m_Halt);

  MEMORY_WRITEBACK: M_W_REG
    port map(i_CLK => iCLK, i_RST => iRST, i_WE => '1', i_Flush => '0',
             i_PC4 => m_PC4, i_RdAddress => m_Rd,
             i_ALUResult => m_ALUResult, i_LoadData => MID_LOAD_DATA,
             i_RegWrite => m_RegWrite, i_MemToReg => m_MemToReg,
             i_AndLink => m_AndLink, i_Halt => m_Halt,
             o_PC4 => w_PC4, o_RdAddress => s_RegWrAddr,
             o_ALUResult => w_ALUResult, o_LoadData => w_LoadData,
             o_RegWrite => w_RegWriteRaw, o_MemToReg => w_MemToReg,
             o_AndLink => w_AndLink, o_Halt => w_Halt);

  d_Halt <= '1' when d_Inst = x"10500073" else '0';

  with MID_CONTROL_IMMTYPE select
    MID_IMMEDIATE_FULL <= 
      (31 downto 12 => d_Inst(31)) & d_Inst(31 downto 25) & d_Inst(11 downto 7) when "001",                      -- S-type
      (31 downto 12 => d_Inst(31)) & d_Inst(7) & d_Inst(30 downto 25) & d_Inst(11 downto 8) & '0' when "010",    -- B-type
      d_Inst(31 downto 12) & x"000" when "011",                                                                  -- U-type
      (31 downto 20 => d_Inst(31)) & d_Inst(19 downto 12) & d_Inst(20) & d_Inst(30 downto 21) & '0' when "100",  -- J-type
      (31 downto 11 => d_Inst(31)) & d_Inst(30 downto 20) when others;                                           -- I-type
             
              
CONTROL_UNIT: control
port MAP(i_opcode        => d_Inst(6 downto 0),
         i_func3         => d_Inst(14 downto 12),
         i_func7         => d_Inst(31 downto 25),
         o_RegWrite      => d_RegWrite,
         o_MemWrite      => d_MemWrite,
         o_ALUSrcA       => MID_ALUSRCA,
         o_ALUSrcB       => MID_ALUSRCB,
         o_MemToReg      => MID_MEMTOREG,
         o_Branch        => MID_CONTROL_BRANCH,
         o_Jump          => MID_CONTROL_JUMP,
         o_AndLink       => MID_CONTROL_ANDLINK,
         o_AndLinkReg    => MID_CONTROL_ANDLINKREG,
         o_ImmediateType => MID_CONTROL_IMMTYPE,
         o_MemSize       => MID_CONTROL_MEMSIZE,
         o_LoadUnsigned  => MID_CONTROL_LOADUNSIGNED,
         o_ALUControl    => MID_CONTROL_ALUCONTROL);

  STORE_ALIGNER: store_align
    port MAP(i_Data       => m_StoreData,
             i_Address    => m_ALUResult(1 downto 0),
             i_Size       => m_MemSize,
             o_Data       => MID_STORE_DATA,
             o_ByteEnable => s_DMemBE);

  LOAD_EXTENDER: load_extend
    port MAP(i_Data     => s_DMemOut,
             i_Address  => m_ALUResult(1 downto 0),
             i_Size     => m_MemSize,
             i_Unsigned => m_LoadUnsigned,
             o_Data     => MID_LOAD_DATA);

  REGISTER_FILE: reg_file
  generic MAP(N => N)
    port MAP(i_CLK       => iCLK,
             i_RST       => iRST,
             i_W_VAL     => s_RegWrData,
             i_W_ADDR    => s_RegWrAddr,
             i_W_EN      => s_RegWr,
             i_R_ADDR_A  => d_Inst(19 downto 15),
             i_R_ADDR_B  => d_Inst(24 downto 20),
             o_R_VAL_A   => MID_REG_A_OUT,
             o_R_VAL_B   => MID_REG_B_OUT);

pc_add_four: add_sub
    generic MAP(N => N)
    port MAP(i_A  => s_PC,
             i_B  => x"00000004",
             i_C  => '0',
             o_S  => MID_PC_NEXT_4,
             o_C  => open);
             
  -- func3(2:1) picks the condition (beq/bne: zero, blt/bge: signed lt, bltu/bgeu: unsigned lt)
  -- and func3(0) inverts it (bne, bge, bgeu)
  with e_Funct3(2 downto 1) select
    MID_BRANCH_COND <= MID_ALU_ZERO when "00",
                       MID_ALU_LT   when "10",
                       MID_ALU_LTU  when "11",
                       '0'          when others;

  MID_BRANCH_TAKEN <= MID_BRANCH_COND xor e_Funct3(0);

  pc_and: andg2
    port MAP(i_A  => e_Branch,
             i_B  => MID_BRANCH_TAKEN,
             o_F  => MID_PC_AND);
             
  pc_or: org2
    port MAP(i_A  => e_Jump,
             i_B  => MID_PC_AND,
             o_F  => MID_PC_MUX_SEL);

  PC_BASE_MUX: mux2t1_N
    generic MAP(N => N)
    port MAP(i_S  => e_AndLinkReg,
             i_D0 => e_PC,
             i_D1 => s_ForwardedA,
             o_O  => MID_PC_BASE);
             
  pc_add_jump_reg: add_sub
    generic MAP(N => N)
    port MAP(i_A  => MID_PC_BASE,
             i_B  => e_Immediate,
             i_C  => '0',
             o_S  => MID_PC_JUMP_REG,
             o_C  => open);

  pc_mux: mux2t1_N
    generic MAP(N  => N)
    port MAP(i_S   => s_Redirect,
         i_D0      => MID_PC_NEXT_4,
         i_D1      => MID_PC_JUMP_REG(31 downto 1) & '0',
         o_O       => MID_PC_NEXT);
             
  PC_REG: pc
  generic MAP(N => N)
    port MAP(i_CLK => iCLK,
             i_RST => iRST,
             i_WE => s_PCWrite,
             i_D   => MID_PC_NEXT,
             o_Q   => s_PC);

  MY_ALU: alu
    generic MAP(N => N)
    port MAP(i_A          => MID_ALU_A_IN,
             i_B          => MID_ALUMUX_OUT,
             i_ALUControl => e_ALUControl,
             o_Result     => MID_ADDSUB_OUT,
             o_Zero       => MID_ALU_ZERO,
             o_CarryOut   => open,
             o_LT         => MID_ALU_LT,
             o_LTU        => MID_ALU_LTU);

with e_ALUSrcA select
    MID_ALU_A_IN <= e_PC          when "01",
                    x"00000000"   when "10",
                    s_ForwardedA  when others;

  ALU_SRC_B_MUX: mux2t1_N
    generic MAP(N => N) 
    port MAP(i_S  => e_ALUSrcB,
             i_D0 => s_ForwardedB,
             i_D1 => e_Immediate,
             o_O  => MID_ALUMUX_OUT);

  AND_LINK_MUX: mux2t1_N
    generic MAP(N  => N)
    port MAP(i_S   => w_AndLink,
         i_D0      => w_PC4,
         i_D1      => w_ALUResult,
         o_O       => MID_BOTMUX_OUT);

  MEM_TO_REG_MUX: mux2t1_N
  generic MAP(N => N) 
    port MAP(i_S  => w_MemToReg,
             i_D0 => MID_BOTMUX_OUT,
             i_D1 => w_LoadData,
             o_O  => MID_REGMUX_OUT);


  s_RegWrData <= MID_REGMUX_OUT;
  e_RegWriteValid <= e_RegWrite and e_InstructionValid;
  m_RegWriteValid <= m_RegWrite and m_InstructionValid;
  s_RegWr <= w_RegWriteRaw and w_InstructionValid and not iRST;
  s_DMemWr <= m_MemWrite and m_InstructionValid and not iRST;
  s_DMemAddr <= m_ALUResult;
  s_DMemData <= MID_STORE_DATA;
  oALUOut <= MID_ADDSUB_OUT;

end structure;

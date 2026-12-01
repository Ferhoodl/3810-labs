library IEEE;
use IEEE.std_logic_1164.all;

entity ExceptionUnit is
    port (
        i_CLK, i_RST : in std_logic;
        i_Instruction, i_PC : in std_logic_vector(31 downto 0);
        i_Valid, i_Accept, i_DrainComplete : in std_logic;

        o_ExceptionRequest, o_ExceptionBlock : out std_logic;
        o_ExceptionPending, o_ExceptionDone : out std_logic;
        o_ExceptionPC : out std_logic_vector(31 downto 0);
        o_ExceptionCause : out std_logic_vector(3 downto 0)
    );
end ExceptionUnit;

architecture behavioral of ExceptionUnit is

    component reg
        generic(N : integer := 32;
                RESET_VALUE : integer := 0);
        port(i_CLK, i_RST, i_WE : in std_logic;
             i_D : in std_logic_vector(N-1 downto 0);
             o_Q : out std_logic_vector(N-1 downto 0));
    end component;


    -- Exception cause codes
    constant CAUSE_ILLEGAL : std_logic_vector(3 downto 0) := "0010";
    constant CAUSE_EBREAK  : std_logic_vector(3 downto 0) := "0011";
    constant CAUSE_ECALL   : std_logic_vector(3 downto 0) := "1011";

    -- Detection and control signals
    signal s_Ecall, s_Ebreak, s_Illegal : std_logic;
    signal s_Request, s_Accepted, s_Pending, s_Done : std_logic;

    signal s_Opcode, s_Funct7 : std_logic_vector(6 downto 0);
    signal s_Funct3 : std_logic_vector(2 downto 0);
    signal s_JalrIllegal, s_BranchIllegal, s_LoadIllegal : std_logic;
    signal s_StoreIllegal, s_ImmIllegal, s_RegIllegal, s_SystemIllegal : std_logic;
    signal s_PendingQ, s_DoneQ : std_logic_vector(0 downto 0);

    -- Exception information
    signal s_PC : std_logic_vector(31 downto 0);
    signal s_Cause, s_DetectedCause : std_logic_vector(3 downto 0);

begin

    -- ECALL and EBREAK detection
    s_Ecall <= '1' when i_Instruction = x"00000073" else '0';
    s_Ebreak <= '1' when i_Instruction = x"00100073" else '0';

    -- Illegal instruction detection
    s_Opcode <= i_Instruction(6 downto 0);
    s_Funct3 <= i_Instruction(14 downto 12);
    s_Funct7 <= i_Instruction(31 downto 25);

    -- JALR
    s_JalrIllegal <= '0' when s_Funct3 = "000" else '1';

    -- Branch instructions
    with s_Funct3 select
        s_BranchIllegal <= '0' when "000" | "001" | "100" | "101" | "110" | "111",
                           '1' when others;

    -- Load instructions
    with s_Funct3 select
        s_LoadIllegal <= '0' when "000" | "001" | "010" | "100" | "101",
                         '1' when others;

    -- Store instructions
    with s_Funct3 select
        s_StoreIllegal <= '0' when "000" | "001" | "010",
                          '1' when others;

    -- Immediate ALU instructions (SLLI, SRLI and SRAI)
    s_ImmIllegal <= '1' when
        (s_Funct3 = "001" and s_Funct7 /= "0000000") or
        (s_Funct3 = "101" and s_Funct7 /= "0000000" and s_Funct7 /= "0100000")
        else '0';

    -- Register ALU instructions
    s_RegIllegal <= '0' when s_Funct7 = "0000000" or
        ((s_Funct3 = "000" or s_Funct3 = "101") and s_Funct7 = "0100000")
        else '1';

    -- SYSTEM instructions
    s_SystemIllegal <= '0' when i_Instruction = x"00000073" or
        i_Instruction = x"00100073" or i_Instruction = x"10500073"
        else '1';

    -- Select illegal instruction result by opcode
    with s_Opcode select
        s_Illegal <= '0'             when "0110111" | "0010111" | "1101111", -- LUI, AUIPC, JAL
                     s_JalrIllegal   when "1100111",
                     s_BranchIllegal when "1100011",
                     s_LoadIllegal   when "0000011",
                     s_StoreIllegal  when "0100011",
                     s_ImmIllegal    when "0010011",
                     s_RegIllegal    when "0110011",
                     s_SystemIllegal when "1110011",
                     '1'             when others;

    -- Select exception cause
    s_DetectedCause <= CAUSE_ECALL when s_Ecall = '1' else
                       CAUSE_EBREAK when s_Ebreak = '1' else
                       CAUSE_ILLEGAL when s_Illegal = '1' else
                       "0000";

    -- Exception request and acceptance
    s_Request <= (s_Ecall or s_Ebreak or s_Illegal) and i_Valid and not s_Pending and not i_RST;
    s_Accepted <= s_Request and i_Accept;

    -- Exception state registers
    -- Capture the first accepted exception
    EXCEPTION_PENDING_REG: reg
        generic map(N => 1, RESET_VALUE => 0)
        port map(i_CLK => i_CLK, i_RST => i_RST, i_WE => s_Accepted,
                 i_D => "1", o_Q => s_PendingQ);

    s_Pending <= s_PendingQ(0);

    EXCEPTION_PC_REG: reg
        generic map(N => 32, RESET_VALUE => 0)
        port map(i_CLK => i_CLK, i_RST => i_RST, i_WE => s_Accepted,
                 i_D => i_PC, o_Q => s_PC);

    EXCEPTION_CAUSE_REG: reg
        generic map(N => 4, RESET_VALUE => 0)
        port map(i_CLK => i_CLK, i_RST => i_RST, i_WE => s_Accepted,
                 i_D => s_DetectedCause, o_Q => s_Cause);

    -- Wait for older instructions to finish
    EXCEPTION_DONE_REG: reg
        generic map(N => 1, RESET_VALUE => 0)
        port map(i_CLK => i_CLK, i_RST => i_RST,
                 i_WE => s_Pending and i_DrainComplete,
                 i_D => "1", o_Q => s_DoneQ);

    s_Done <= s_DoneQ(0);

    -- Exception outputs
    o_ExceptionRequest <= s_Request;
    o_ExceptionBlock <= s_Accepted or s_Pending;
    o_ExceptionPending <= s_Pending;
    o_ExceptionDone <= s_Done;
    o_ExceptionPC <= s_PC;
    o_ExceptionCause <= s_Cause;

end behavioral;

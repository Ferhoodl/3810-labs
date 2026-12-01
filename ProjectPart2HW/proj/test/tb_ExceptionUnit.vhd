library IEEE;
use IEEE.std_logic_1164.all;
use std.env.all;

entity tb_ExceptionUnit is
    generic(gCLK_HPER : time := 10 ns);
end tb_ExceptionUnit;

architecture behavioral of tb_ExceptionUnit is

    signal s_CLK, s_RST : std_logic := '0';
    signal s_Instruction, s_PC : std_logic_vector(31 downto 0) := (others => '0');
    signal s_Valid, s_Accept, s_DrainComplete : std_logic := '0';

    signal s_ExceptionRequest, s_ExceptionBlock : std_logic;
    signal s_ExceptionPending, s_ExceptionDone : std_logic;
    signal s_ExceptionPC : std_logic_vector(31 downto 0);
    signal s_ExceptionCause : std_logic_vector(3 downto 0);

    constant cCLK_PER : time := gCLK_HPER * 2;
begin

    -- Exception unit
    DUT: entity work.ExceptionUnit
    port map(
        i_CLK => s_CLK,
        i_RST => s_RST,
        i_Instruction => s_Instruction,
        i_PC => s_PC,
        i_Valid => s_Valid,
        i_Accept => s_Accept,
        i_DrainComplete => s_DrainComplete,
        o_ExceptionRequest => s_ExceptionRequest,
        o_ExceptionBlock => s_ExceptionBlock,
        o_ExceptionPending => s_ExceptionPending,
        o_ExceptionDone => s_ExceptionDone,
        o_ExceptionPC => s_ExceptionPC,
        o_ExceptionCause => s_ExceptionCause
    );

    -- Clock generation
    P_CLK: process
    begin
        s_CLK <= '1';
        wait for gCLK_HPER;
        s_CLK <= '0';
        wait for gCLK_HPER;
    end process;

        -- Exception tests
    P_TEST: process

        procedure reset_unit is
        begin
            s_Valid <= '0';
            s_Accept <= '0';
            s_DrainComplete <= '0';

            s_RST <= '0';
            wait for gCLK_HPER / 2;
            s_RST <= '1';
            wait for gCLK_HPER * 2;
            s_RST <= '0';

            wait until falling_edge(s_CLK);
            wait for gCLK_HPER / 2;
        end procedure;

    begin
        reset_unit;

        -- Verify initial state
        assert s_ExceptionRequest = '0' report "Reset: Request not cleared" severity failure;
        assert s_ExceptionBlock = '0' report "Reset: Block not cleared" severity failure;
        assert s_ExceptionPending = '0' report "Reset: Pending not cleared" severity failure;
        assert s_ExceptionDone = '0' report "Reset: Done not cleared" severity failure;
        assert s_ExceptionPC = x"00000000" report "Reset: PC not cleared" severity failure;
        assert s_ExceptionCause = "0000" report "Reset: Cause not cleared" severity failure;

        report "Reset test passed";

        -- "Normal" instruction tests
        s_Valid <= '1';
        s_Accept <= '1';

        -- ADDI
        s_Instruction <= x"00500293";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "ADDI: False exception" severity failure;

        -- ADD
        s_Instruction <= x"006283B3";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "ADD: False exception" severity failure;

        -- LW
        s_Instruction <= x"00032283";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "LW: False exception" severity failure;

        -- SW
        s_Instruction <= x"00532023";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "SW: False exception" severity failure;

        -- BEQ
        s_Instruction <= x"00628463";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "BEQ: False exception" severity failure;

        -- JAL
        s_Instruction <= x"008000EF";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "JAL: False exception" severity failure;

        -- WFI
        s_Instruction <= x"10500073";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '0' report "WFI: False exception" severity failure;

        -- Verify no exception was accepted
        assert s_ExceptionPending = '0' report "Unexpected pending exception" severity failure;
        assert s_ExceptionBlock = '0' report "Unexpected pipeline block" severity failure;
        assert s_ExceptionDone = '0' report "Unexpected exception completion" severity failure;

        report "Normal instruction tests passed";

        -- ECALL detection
        s_Instruction <= x"00000073";
        s_PC <= x"00400010";
        s_Accept <= '0';
        wait for cCLK_PER;

        assert s_ExceptionRequest = '1' report "ECALL: Not detected" severity failure;
        assert s_ExceptionPending = '0' report "ECALL: Accepted without permission" severity failure;
        assert s_ExceptionBlock = '0' report "ECALL: Premature block" severity failure;

        -- Accept ECALL
        s_Accept <= '1';
        wait for cCLK_PER;

        assert s_ExceptionPending = '1' report "ECALL: Not accepted" severity failure;
        assert s_ExceptionBlock = '1' report "ECALL: Block not asserted" severity failure;
        assert s_ExceptionRequest = '0' report "ECALL: Repeated request" severity failure;
        assert s_ExceptionPC = x"00400010" report "ECALL: Incorrect PC" severity failure;
        assert s_ExceptionCause = "1011" report "ECALL: Incorrect cause" severity failure;
        assert s_ExceptionDone = '0' report "ECALL: Premature completion" severity failure;

        -- Wait for pipeline drain
        wait for cCLK_PER * 3;
        assert s_ExceptionDone = '0' report "ECALL: Completed before drain" severity failure;

        -- Complete exception
        s_DrainComplete <= '1';
        wait for cCLK_PER;

        assert s_ExceptionDone = '1' report "ECALL: Not completed" severity failure;
        assert s_ExceptionBlock = '1' report "ECALL: Block released" severity failure;

        report "ECALL tests passed";

        -- Attempt to overwrite the stored exception
        s_DrainComplete <= '0';
        s_Instruction <= x"00100073";
        s_PC <= x"00400020";
        wait for cCLK_PER;

        assert s_ExceptionRequest = '0' report "Unexpected second exception request" severity failure;
        assert s_ExceptionPC = x"00400010" report "Exception PC overwritten" severity failure;
        assert s_ExceptionCause = "1011" report "Exception cause overwritten" severity failure;
        assert s_ExceptionPending = '1' report "Pending status lost" severity failure;
        assert s_ExceptionDone = '1' report "Completion status lost" severity failure;
        assert s_ExceptionBlock = '1' report "Pipeline block released" severity failure;

        report "Exception preservation test passed";

        -- Reset after exception
        reset_unit;

        assert s_ExceptionRequest = '0' report "Reset: Request not cleared" severity failure;
        assert s_ExceptionBlock = '0' report "Reset: Block not cleared" severity failure;
        assert s_ExceptionPending = '0' report "Reset: Pending not cleared" severity failure;
        assert s_ExceptionDone = '0' report "Reset: Done not cleared" severity failure;
        assert s_ExceptionPC = x"00000000" report "Reset: PC not cleared" severity failure;
        assert s_ExceptionCause = "0000" report "Reset: Cause not cleared" severity failure;

        report "Post-exception reset test passed";

        -- Invalid instruction suppression
        s_Valid <= '0';
        s_Accept <= '1';
        s_Instruction <= x"00000073";
        wait for cCLK_PER;

        assert s_ExceptionRequest = '0' report "Invalid ECALL detected" severity failure;
        assert s_ExceptionPending = '0' report "Invalid ECALL accepted" severity failure;

        s_Instruction <= x"FFFFFFFF";
        wait for cCLK_PER;

        assert s_ExceptionRequest = '0' report "Invalid instruction detected" severity failure;
        assert s_ExceptionBlock = '0' report "Invalid instruction blocked pipeline" severity failure;
        assert s_ExceptionPending = '0' report "Invalid instruction accepted" severity failure;

        report "Instruction validity tests passed";

        -- Wrong-path exception
        s_Valid <= '1';
        s_Accept <= '0';
        s_Instruction <= x"00000073";
        s_PC <= x"00400030";
        wait for cCLK_PER;

        assert s_ExceptionRequest = '1' report "Wrong-path ECALL not detected" severity failure;
        assert s_ExceptionPending = '0' report "Wrong-path ECALL accepted" severity failure;
        assert s_ExceptionBlock = '0' report "Wrong-path ECALL blocked pipeline" severity failure;

        -- Simulate flushing the instruction
        s_Valid <= '0';
        wait for cCLK_PER;

        assert s_ExceptionRequest = '0' report "Flushed exception still requested" severity failure;
        assert s_ExceptionPending = '0' report "Flushed exception retained" severity failure;
        assert s_ExceptionPC = x"00000000" report "Wrong-path PC captured" severity failure;
        assert s_ExceptionCause = "0000" report "Wrong-path cause captured" severity failure;

        report "Wrong-path exception tests passed";

        -- EBREAK detection
        reset_unit;
        s_Instruction <= x"00100073";
        s_PC <= x"00400040";
        s_Valid <= '1';
        s_Accept <= '0';
        wait for cCLK_PER;

        assert s_ExceptionRequest = '1' report "EBREAK not detected" severity failure;
        assert s_ExceptionPending = '0' report "EBREAK prematurely accepted" severity failure;

        -- Accept EBREAK
        s_Accept <= '1';
        wait for cCLK_PER;

        assert s_ExceptionPending = '1' report "EBREAK not accepted" severity failure;
        assert s_ExceptionBlock = '1' report "EBREAK block not asserted" severity failure;
        assert s_ExceptionPC = x"00400040" report "EBREAK incorrect PC" severity failure;
        assert s_ExceptionCause = "0011" report "EBREAK incorrect cause" severity failure;
        assert s_ExceptionDone = '0' report "EBREAK premature completion" severity failure;

        -- Attempt another exception while draining
        s_Instruction <= x"00000073";
        s_PC <= x"00400044";
        wait for cCLK_PER;

        assert s_ExceptionRequest = '0' report "Second exception requested while draining" severity failure;
        assert s_ExceptionPC = x"00400040" report "Pending exception PC overwritten" severity failure;
        assert s_ExceptionCause = "0011" report "Pending exception cause overwritten" severity failure;

        -- Complete EBREAK
        s_DrainComplete <= '1';
        wait for cCLK_PER;

        assert s_ExceptionDone = '1' report "EBREAK not completed" severity failure;

        report "EBREAK tests passed";

        -- Illegal instruction detection
        reset_unit;
        s_Valid <= '1';
        s_Accept <= '0';

        -- Unsupported opcode
        s_Instruction <= x"FFFFFFFF";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal opcode not detected" severity failure;

        -- Invalid JALR funct3
        s_Instruction <= x"00001067";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal JALR not detected" severity failure;

        -- Invalid branch funct3
        s_Instruction <= x"00003063";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal branch not detected" severity failure;

        -- Invalid load funct3
        s_Instruction <= x"00003003";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal load not detected" severity failure;

        -- Invalid store funct3
        s_Instruction <= x"00003023";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal store not detected" severity failure;

        -- Invalid SLLI funct7
        s_Instruction <= x"02001013";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal SLLI not detected" severity failure;

        -- Unsupported MUL instruction
        s_Instruction <= x"02000033";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Unsupported MUL not detected" severity failure;

        -- Unsupported SYSTEM instruction
        s_Instruction <= x"00200073";
        wait for cCLK_PER;
        assert s_ExceptionRequest = '1' report "Illegal SYSTEM instruction not detected" severity failure;

        -- Verify no exception was accepted
        assert s_ExceptionPending = '0' report "Illegal instruction prematurely accepted" severity failure;

        report "Illegal instruction detection tests passed";

        -- Accept illegal instruction
        s_Instruction <= x"FFFFFFFF";
        s_PC <= x"00400050";
        s_Accept <= '1';
        wait for cCLK_PER;

        assert s_ExceptionPending = '1' report "Illegal instruction not accepted" severity failure;
        assert s_ExceptionBlock = '1' report "Illegal instruction block not asserted" severity failure;
        assert s_ExceptionPC = x"00400050" report "Illegal instruction incorrect PC" severity failure;
        assert s_ExceptionCause = "0010" report "Illegal instruction incorrect cause" severity failure;
        assert s_ExceptionDone = '0' report "Illegal instruction premature completion" severity failure;

        -- Complete illegal instruction exception
        s_DrainComplete <= '1';
        wait for cCLK_PER;

        assert s_ExceptionDone = '1' report "Illegal instruction exception not completed" severity failure;

        report "Illegal instruction acceptance tests passed";

        -- Final reset
        reset_unit;

        assert s_ExceptionRequest = '0' report "Final reset: Request not cleared" severity failure;
        assert s_ExceptionBlock = '0' report "Final reset: Block not cleared" severity failure;
        assert s_ExceptionPending = '0' report "Final reset: Pending not cleared" severity failure;
        assert s_ExceptionDone = '0' report "Final reset: Done not cleared" severity failure;
        assert s_ExceptionPC = x"00000000" report "Final reset: PC not cleared" severity failure;
        assert s_ExceptionCause = "0000" report "Final reset: Cause not cleared" severity failure;

        report "All exception unit tests passed";
        finish;
        wait;

    end process;

end behavioral;
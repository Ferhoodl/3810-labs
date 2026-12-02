library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use std.env.all;

entity tb_ProcessorExceptions is
    generic(TEST_ID : integer range 1 to 5 := 1);
end tb_ProcessorExceptions;

architecture behavioral of tb_ProcessorExceptions is

    signal CLK : std_logic := '0';
    signal RST : std_logic := '1';
    signal alu_out : std_logic_vector(31 downto 0);

    type write_list_t is array(natural range <>) of
        std_logic_vector(36 downto 0);

    function expected_registers(id : integer)
        return write_list_t is
    begin
        case id is
            when 1 | 3 =>
                return (0 => "00101" & x"0000002A");

            when 2 =>
                return (
                    "00101" & x"0000002A",
                    "00111" & x"00000007",
                    "01000" & x"00000008"
                );

            when 4 =>
                return (
                    "01010" & x"10010000",
                    "01011" & x"0000007B",
                    "01010" & x"10010000"
                );

            when 5 =>
                return (
                    "00101" & x"00000007",
                    "00110" & x"00000007",
                    "01000" & x"00000008"
                );

            when others =>
                return (0 => (others => '0'));
        end case;
    end function;

    constant EXPECTED_WRITES : write_list_t :=
        expected_registers(TEST_ID);

    type pc_array_t is array(1 to 5) of
        std_logic_vector(31 downto 0);

    type cause_array_t is array(1 to 5) of
        std_logic_vector(3 downto 0);

    constant EXPECTED_PC : pc_array_t := (
        x"00400010",
        x"00400018",
        x"00400010",
        x"00400028",
        x"00000000"
    );

    constant EXPECTED_CAUSE : cause_array_t := (
        "0011", "0011", "0010", "0011", "0000"
    );

begin

    CLK <= not CLK after 10 ns;
    RST <= '0' after 25 ns;

    MyRiscv: entity work.RISCV_Processor
        generic map(N => 32)
        port map(
            iCLK => CLK,
            iRST => RST,
            iInstLd => '0',
            iInstAddr => (others => '0'),
            iInstExt => (others => '0'),
            oALUOut => alu_out
        );

    P_TEST: process

        alias regWr is
            <<signal MyRiscv.s_RegWr : std_logic>>;

        alias regAddr is
            <<signal MyRiscv.s_RegWrAddr :
                std_logic_vector(4 downto 0)>>;

        alias regData is
            <<signal MyRiscv.s_RegWrData :
                std_logic_vector(31 downto 0)>>;

        alias memWr is
            <<signal MyRiscv.s_DMemWr : std_logic>>;

        alias memAddr is
            <<signal MyRiscv.s_DMemAddr :
                std_logic_vector(31 downto 0)>>;

        alias memData is
            <<signal MyRiscv.s_DMemData :
                std_logic_vector(31 downto 0)>>;

        alias memBE is
            <<signal MyRiscv.DMem.be :
                std_logic_vector(3 downto 0)>>;

        alias excPC is
            <<signal MyRiscv.s_ExceptionPC :
                std_logic_vector(31 downto 0)>>;

        alias excCause is
            <<signal MyRiscv.s_ExceptionCause :
                std_logic_vector(3 downto 0)>>;

        alias excPending is
            <<signal MyRiscv.s_ExceptionPending : std_logic>>;

        alias excDone is
            <<signal MyRiscv.s_ExceptionDone : std_logic>>;

        alias excBlock is
            <<signal MyRiscv.s_ExceptionBlock : std_logic>>;

        alias drainComplete is
            <<signal MyRiscv.s_DrainComplete : std_logic>>;

        alias halt is
            <<signal MyRiscv.s_Halt : std_logic>>;

        alias haltDone is
            <<signal MyRiscv.s_HaltDone : std_logic>>;

        variable reg_count : natural := 0;
        variable mem_count : natural := 0;
        variable halt_cycles : natural := 0;

    begin

        wait until RST = '0';

        report "Starting TEST_ID " & integer'image(TEST_ID);

        for cycle in 0 to 100 loop

            wait until rising_edge(CLK);

            -- Verify architectural register writes.
            if regWr = '1' and regAddr /= "00000" then

                assert reg_count < EXPECTED_WRITES'length
                    report "Unexpected register write"
                    severity failure;

                if reg_count < EXPECTED_WRITES'length then

                    assert (regAddr & regData) =
                        EXPECTED_WRITES(reg_count)
                        report "Incorrect register write: x" &
                            integer'image(
                                to_integer(unsigned(regAddr))) &
                            " = " & to_hstring(regData)
                        severity failure;

                end if;

                report "Correct register write: x" &
                    integer'image(to_integer(unsigned(regAddr))) &
                    " = " & to_hstring(regData);

                reg_count := reg_count + 1;

            end if;

            -- Verify older store completion.
            if memWr = '1' then

                assert TEST_ID = 4 and mem_count = 0
                    report "Unexpected memory write"
                    severity failure;

                assert memAddr = x"10010000"
                    report "Incorrect store address"
                    severity failure;

                assert memData = x"0000007B"
                    report "Incorrect store data"
                    severity failure;

                assert memBE = "1111"
                    report "Incorrect byte enables"
                    severity failure;

                report "Correct older memory store";

                mem_count := mem_count + 1;

            end if;

            -- Wrong-path exceptions must never be accepted.
            if TEST_ID = 5 then

                assert excPending = '0' and excDone = '0'
                    report "Wrong-path exception accepted"
                    severity failure;

            end if;

            -- Verify captured exception information.
            if excPending = '1' then

                assert excPC = EXPECTED_PC(TEST_ID)
                    report "Incorrect exception PC: " &
                        to_hstring(excPC)
                    severity failure;

                assert excCause = EXPECTED_CAUSE(TEST_ID)
                    report "Incorrect exception cause: " &
                        to_hstring(excCause)
                    severity failure;

                assert excBlock = '1'
                    report "Pending exception not blocking"
                    severity failure;

            end if;

            -- Exception cannot finish before older work drains.
            if excDone = '1' then

                assert drainComplete = '1'
                    report "Exception completed before drain"
                    severity failure;

            end if;

            if halt_cycles > 0 then

                assert halt = '1'
                    report "Processor resumed after halt"
                    severity failure;

            end if;

            if halt = '1' then

                assert reg_count = EXPECTED_WRITES'length
                    report "Missing older register writes"
                    severity failure;

                if TEST_ID = 4 then

                    assert mem_count = 1
                        report "Missing older memory store"
                        severity failure;

                else

                    assert mem_count = 0
                        report "Unexpected memory stores"
                        severity failure;

                end if;

                assert excPC = EXPECTED_PC(TEST_ID)
                    report "Incorrect final exception PC"
                    severity failure;

                assert excCause = EXPECTED_CAUSE(TEST_ID)
                    report "Incorrect final exception cause"
                    severity failure;

                if TEST_ID = 5 then

                    assert haltDone = '1' and
                        excDone = '0' and excPending = '0'
                        report "Incorrect normal halt"
                        severity failure;

                else

                    assert haltDone = '0' and
                        excDone = '1' and excPending = '1'
                        report "Incorrect exception halt"
                        severity failure;

                end if;

                -- Observe additional cycles after termination.
                halt_cycles := halt_cycles + 1;

                if halt_cycles = 4 then

                    report "Exception PC: " & to_hstring(excPC);
                    report "Exception cause: " &
                        to_hstring(excCause);

                    report "PASS: TEST_ID " &
                        integer'image(TEST_ID);

                    finish;
                    wait;

                end if;

            end if;

        end loop;

        assert false
            report "TIMEOUT: Processor failed to finish"
            severity failure;

        wait;

    end process;

end behavioral;

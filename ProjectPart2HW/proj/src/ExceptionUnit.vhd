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


    -- Exception cause codes
    constant CAUSE_ILLEGAL : std_logic_vector(3 downto 0) := "0010";
    constant CAUSE_EBREAK  : std_logic_vector(3 downto 0) := "0011";
    constant CAUSE_ECALL   : std_logic_vector(3 downto 0) := "1011";

    -- Detection and control signals
    signal s_Ecall, s_Ebreak, s_Illegal : std_logic;
    signal s_Request, s_Accepted, s_Pending, s_Done : std_logic;

    -- Exception information
    signal s_PC : std_logic_vector(31 downto 0);
    signal s_Cause, s_DetectedCause : std_logic_vector(3 downto 0);

begin

    -- ECALL and EBREAK detection
    s_Ecall <= '1' when i_Instruction = x"00000073" else '0';
    s_Ebreak <= '1' when i_Instruction = x"00100073" else '0';

    -- Illegal instruction detection
    process(i_Instruction)
    begin
        s_Illegal <= '0';

        case i_Instruction(6 downto 0) is

            -- LUI, AUIPC, JAL
            when "0110111" | "0010111" | "1101111" =>
                null;

            -- JALR
            when "1100111" =>
                if not (i_Instruction(14 downto 12) = "000") then
                    s_Illegal <= '1';
                end if;

            -- Branch instructions
            when "1100011" =>
                case i_Instruction(14 downto 12) is
                    when "000" | "001" | "100" | "101" | "110" | "111" => null;
                    when others => s_Illegal <= '1';
                end case;

            -- Load instructions
            when "0000011" =>
                case i_Instruction(14 downto 12) is
                    when "000" | "001" | "010" | "100" | "101" => null;
                    when others => s_Illegal <= '1';
                end case;

            -- Store instructions
            when "0100011" =>
                case i_Instruction(14 downto 12) is
                    when "000" | "001" | "010" => null;
                    when others => s_Illegal <= '1';
                end case;

            -- Immediate ALU instructions
            when "0010011" =>
                case i_Instruction(14 downto 12) is

                    -- SLLI
                    when "001" =>
                        if not (i_Instruction(31 downto 25) = "0000000") then
                            s_Illegal <= '1';
                        end if;

                    -- SRLI and SRAI
                    when "101" =>
                        if not (i_Instruction(31 downto 25) = "0000000" or i_Instruction(31 downto 25) = "0100000") then
                            s_Illegal <= '1';
                        end if;

                    when others => null;
                end case;

            -- Register ALU instructions
            when "0110011" =>
                if i_Instruction(14 downto 12) = "000" or i_Instruction(14 downto 12) = "101" then
                    if not (i_Instruction(31 downto 25) = "0000000" or i_Instruction(31 downto 25) = "0100000") then
                        s_Illegal <= '1';
                    end if;
                elsif not (i_Instruction(31 downto 25) = "0000000") then
                    s_Illegal <= '1';
                end if;

            -- SYSTEM instructions
            when "1110011" =>
                if not (i_Instruction = x"00000073" or i_Instruction = x"00100073" or i_Instruction = x"10500073") then
                    s_Illegal <= '1';
                end if;

            -- Unsupported opcode
            when others => s_Illegal <= '1';

        end case;
    end process;

    -- Select exception cause
    s_DetectedCause <= CAUSE_ECALL when s_Ecall = '1' else
                       CAUSE_EBREAK when s_Ebreak = '1' else
                       CAUSE_ILLEGAL when s_Illegal = '1' else
                       "0000";

    -- Exception request and acceptance
    s_Request <= (s_Ecall or s_Ebreak or s_Illegal) and i_Valid and not s_Pending and not i_RST;
    s_Accepted <= s_Request and i_Accept;

    -- Exception state registers
    process(i_CLK, i_RST)
    begin
        if i_RST = '1' then
            s_Pending <= '0';
            s_Done <= '0';
            s_PC <= (others => '0');
            s_Cause <= (others => '0');

        elsif rising_edge(i_CLK) then

            -- Capture the first accepted exception
            if s_Accepted = '1' then
                s_Pending <= '1';
                s_PC <= i_PC;
                s_Cause <= s_DetectedCause;
            end if;

            -- Wait for older instructions to finish
            if s_Pending = '1' and i_DrainComplete = '1' then
                s_Done <= '1';
            end if;

        end if;
    end process;

    -- Exception outputs
    o_ExceptionRequest <= s_Request;
    o_ExceptionBlock <= s_Accepted or s_Pending;
    o_ExceptionPending <= s_Pending;
    o_ExceptionDone <= s_Done;
    o_ExceptionPC <= s_PC;
    o_ExceptionCause <= s_Cause;

end behavioral;
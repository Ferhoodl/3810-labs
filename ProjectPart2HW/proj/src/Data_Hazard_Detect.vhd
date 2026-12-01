-------------------------------------------------------------------------
-- Troy Tomson
-- Student in CpRE 3810
-- Iowa State University
-------------------------------------------------------------------------


-- Data_Hazard_Detect.vhd
-------------------------------------------------------------------------
-- DESCRIPTION: This file contains a structural implementation for an
-- adder/subtracter unit.
--
-- 11/28/2026: created
-------------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;

entity Data_Hazard_Detect is
  port(
      ID_rs1 : in STD_LOGIC_VECTOR(4 downto 0);
      ID_rs2 : in STD_LOGIC_VECTOR(4 downto 0);
      ID_Uses_rs1 : in STD_LOGIC;
      ID_Uses_rs2 : in STD_LOGIC;
      
      EX_rd : in STD_LOGIC_VECTOR(4 downto 0);
      EX_RegWrite : in STD_LOGIC;
      
      o_stall : out STD_LOGIC
      );

end Data_Hazard_Detect;

architecture arch of Data_Hazard_Detect is
begin

  o_stall <= '1' when
             (EX_RegWrite = '1') and
             (EX_rd /= "00000") and
             (
               (ID_Uses_rs1 = '1' and ID_rs1 = EX_rd) or
               (ID_Uses_rs2 = '1' and ID_rs2 = EX_rd)
             )
             else '0';

end arch;

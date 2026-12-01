-------------------------------------------------------------------------
-- Troy Tomson
-- Student in CpRE 3810
-- Iowa State University
-------------------------------------------------------------------------
-- Data_Hazard_Detect.vhd
-- 11/28/2026: created
-- 11/30/2026: added forwarding and load-use hazard detection
library IEEE;
use IEEE.std_logic_1164.all;

entity Data_Hazard_Detect is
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
end Data_Hazard_Detect;

architecture arch of Data_Hazard_Detect is

  signal s_MEM_HazardA, s_MEM_HazardB : STD_LOGIC;
  signal s_WB_HazardA, s_WB_HazardB : STD_LOGIC;
  
begin

  s_MEM_HazardA <= '1' when
      MEM_RegWrite = '1' and MEM_rd /= "00000" and
      MEM_rd = EX_rs1 else '0';
      
  s_MEM_HazardB <= '1' when
      MEM_RegWrite = '1' and MEM_rd /= "00000" and
      MEM_rd = EX_rs2 else '0';
      
  s_WB_HazardA <= '1' when
      WB_RegWrite = '1' and WB_rd /= "00000" and
      WB_rd = EX_rs1 else '0';
      
  s_WB_HazardB <= '1' when
      WB_RegWrite = '1' and WB_rd /= "00000" and
      WB_rd = EX_rs2 else '0';
      
  o_ForwardA <= "10" when s_MEM_HazardA = '1' and MEM_MemToReg = '0'
                else "01" when s_WB_HazardA = '1' and s_MEM_HazardA = '0'
                else "00";
                
  o_ForwardB <= "10" when s_MEM_HazardB = '1' and MEM_MemToReg = '0'
                else "01" when s_WB_HazardB = '1' and s_MEM_HazardB = '0'
                else "00";
                
  o_stall <= '1' when EX_RegWrite = '1' and EX_MemToReg = '1' and
      EX_rd /= "00000" and
      ((ID_Uses_rs1 = '1' and ID_rs1 = EX_rd) or
       (ID_Uses_rs2 = '1' and ID_rs2 = EX_rd)) else '0';
       
end arch;

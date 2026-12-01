-------------------------------------------------------------------------
-- Isaiah Steele
-- Student in CpRE 3810
-- Iowa State University
-------------------------------------------------------------------------


-- hdu.vhd
-------------------------------------------------------------------------
-- DESCRIPTION: This file contains a structural implementation for a
-- control hazard unit.
--
-- 10/26/2026: created
-------------------------------------------------------------------------


library IEEE;
use IEEE.std_logic_1164.all;

entity control_hazard_unit is
  port(
    i_Branch      : in  std_logic; -- branch
    i_Jump        : in  std_logic; -- jump
    i_BranchTaken : in  std_logic; -- MID_BRANCH_TAKEN
    o_Flush_FD    : out std_logic; -- Flush fetch/decode (kills instruction in fetch)
    o_Flush_DE    : out std_logic  -- Flush decode/execute (kills instruction in decode)
  );
end control_hazard_unit;

architecture dataflow of control_hazard_unit is
  signal s_Redirect : std_logic;
begin
  s_Redirect <= i_Jump or (i_Branch and i_BranchTaken);
  o_Flush_FD <= s_Redirect;
  o_Flush_DE <= s_Redirect;
end dataflow;
-- Xbox 360 N-RGH 1 (Based on RGH 1 by GliGLi and Tiros) @ 48MHz (STBY_CLK) 
   
-- Credits:

-- Original RGH 1 code: GliGli and Tiros (reset_glitch_hack)

-- NAND CE Glitch Anchor Code (adapted to phats): Balika011 (NandChipEnableGlitch)

-- Merged & tweaked by: K-e-M-e-X (me)

-- DISCLAIMER: NONE of this code is my own nor am i taking credit for it, i am simply
-- the merger of these 2 pieces of brilliant code (Claude was used to merge the 2 pieces
-- of code together and ChatGPT & I refined it)

-- Stuff that varies from normal RGH 1:

-- Wire up whatever is normally POST on your glitch chip (Matrix, Coolrunner, ETC.)
-- to NAND CE# instead of the normal POST.

-- Scope your boots first to see which NAND_CE falling-edge counts line up with
-- GliGli's original 0x36/0x37 PLL slowdown assertion and the function right after
-- 0x39 (or you can just guess), then plug those counts into the generics below.

-- YOU WILL HAVE TO COMPILE THIS CODE YOURSELF!

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity main is
  generic (
    -- NAND_CE falling-edge counts -- set these from your scoped boot captures.
    --
    -- SAFE "no-op" DEFAULTS: CE_WINDOW_MAX (10) < CE_GLITCH_ARM (200) forms an
    -- impossible window. The design does nothing until real values are filled in.
    -- Do NOT synthesise with these defaults and expect a glitch.
    CE_PLL_START   : integer := 10;  -- CE edge count to assert PLL slowdown (~0x36/0x37)
    CE_GLITCH_ARM  : integer := 20;  -- CE edge count to start the fine-delay counter (~0x39)
    CE_WINDOW_MAX  : integer := 30;   -- CE edge count ceiling; abort if passed before arming

    -- 48MHz cycle timings (GliGli's RGH 1 originals: zephyr 1723, falcon 1603, jasper 1628)
    WIDTH_RESET_START : integer := 1603;
    WIDTH_RESET_END   : integer := 5;
    WIDTH_BYPASS_END  : integer := 48000
  );
  port (
    DBG            : out   STD_LOGIC := '0';
    NAND_CE        : in    STD_LOGIC;        -- NAND chip enable, active low (CE#)
    CLK            : in    STD_LOGIC;        -- 48 MHz standby clock
    CPU_PLL_BYPASS : out   STD_LOGIC := '0';
    CPU_RESET      : inout STD_LOGIC := 'Z'
  );
end main;

architecture counter of main is

  constant CNT_WIDTH : integer := 17; -- 17-bit: headroom for large WIDTH_* generic combos
  constant CE_WIDTH  : integer := 12; -- 12-bit: up to 4095 CE edges; shrink after calibration

  -- Derived timing thresholds (chained from generics, matching GliGli's original style)
  constant TIME_RESET_START : integer := WIDTH_RESET_START;
  constant TIME_RESET_END   : integer := TIME_RESET_START + WIDTH_RESET_END;
  constant TIME_BYPASS_END  : integer := TIME_RESET_END   + WIDTH_BYPASS_END;

  signal cnt      : unsigned(CNT_WIDTH-1 downto 0) := (others => '0');
  signal ce_cnt   : unsigned(CE_WIDTH-1 downto 0)  := (others => '0');

  -- 2-stage synchronisers: NAND_CE and CPU_RESET are asynchronous to CLK.
  -- NAND_CE gets 3 stages so we can do registered edge detection on the
  -- already-synchronised output without an extra signal.
  signal ce_sync  : STD_LOGIC_VECTOR(2 downto 0) := "111"; -- shift: [2]=oldest [0]=newest
  signal rst_sync : STD_LOGIC_VECTOR(1 downto 0) := "11";  -- shift: [1]=synced [0]=raw

  signal pll_on   : STD_LOGIC := '0'; -- registered: drives CPU_PLL_BYPASS
  signal cnt_run  : STD_LOGIC := '0'; -- registered: fine-delay counter is active
  signal finished : STD_LOGIC := '0'; -- registered: bypass attempt complete, stand down

begin

  process(CLK) is
    variable ce_prev : STD_LOGIC;
    variable ce_now  : STD_LOGIC;
  begin
    if rising_edge(CLK) then

      -- Clock NAND_CE and CPU_RESET through their synchroniser chains.
      -- New sample enters at index 0 and shifts toward the high index each cycle.
      ce_sync  <= ce_sync(1 downto 0) & NAND_CE;
      rst_sync <= rst_sync(0) & CPU_RESET;

      -- Alias synchroniser taps into readable variable names.
      -- ce_now  = NAND_CE one cycle ago  (first FF, metastability resolved)
      -- ce_prev = NAND_CE two cycles ago (second FF, used for edge comparison)
      ce_now  := ce_sync(1);
      ce_prev := ce_sync(2);

      -- -----------------------------------------------------------------------
      -- External reset detection
      --
      -- Accept a hardware CPU_RESET only when cnt_run = '0' (we are NOT in an
      -- active bypass sequence).  Using cnt_run as the guard -- rather than the
      -- old self_rst variable -- correctly covers the entire bypass window,
      -- including the hold-high phase after the glitch pulse.
      --
      -- WHY self_rst WAS WRONG:
      --   self_rst checked cnt against [TIME_RESET_START, TIME_RESET_END).
      --   On the first cycle after the pulse ended, cnt left that window and
      --   self_rst went FALSE, but rst_sync(1) still read '0' (1-cycle pipeline
      --   lag from the synchroniser).  That made the reset condition true for one
      --   spurious cycle, snapping cnt_run back to '0' and immediately releasing
      --   CPU_RESET to 'Z' instead of holding it high for the rest of the bypass
      --   window -- exactly what we do NOT want.
      --
      --   cnt_run stays '1' for the entire bypass window (pulse + hold-high),
      --   so it blocks that spurious reset cleanly without any timing assumptions
      --   about how many synchroniser stages we have.
      -- -----------------------------------------------------------------------
      if (rst_sync(1) = '0') and (cnt_run = '0') then
        ce_cnt   <= (others => '0');
        cnt      <= (others => '0');
        pll_on   <= '0';
        cnt_run  <= '0';
        finished <= '0';

      else
        -- Count falling edges on active-low NAND CE# using synchronised taps
        if (ce_prev = '1') and (ce_now = '0') then
          if ce_cnt < (2**CE_WIDTH - 1) then
            ce_cnt <= ce_cnt + 1;
          end if;
        end if;

        -- Assert PLL slowdown once CE edge count reaches the PLL-start threshold.
        -- Equivalent of GliGli's postcnt reaching POST_37 (0x37).
        if (finished = '0') and (to_integer(ce_cnt) >= CE_PLL_START) then
          pll_on <= '1';
        end if;

        -- Arm the fine-delay counter once CE count is in [CE_GLITCH_ARM, CE_WINDOW_MAX].
        -- Equivalent of GliGli's postcnt reaching POST_39 (0x39).
        -- If ce_cnt overshoots CE_WINDOW_MAX without arming, stand down cleanly.
        if (finished = '0') and (cnt_run = '0') then
          if (to_integer(ce_cnt) >= CE_GLITCH_ARM) and
             (to_integer(ce_cnt) <= CE_WINDOW_MAX) then
            cnt_run <= '1';
          elsif to_integer(ce_cnt) > CE_WINDOW_MAX then
            pll_on   <= '0';
            finished <= '1';
          end if;
        end if;

        -- Fine-delay counter: runs at 48 MHz from arm until bypass window expires.
        if cnt_run = '1' then
          if to_integer(cnt) < TIME_BYPASS_END then
            cnt <= cnt + 1;
          else
            cnt_run  <= '0';
            pll_on   <= '0';
            finished <= '1';
          end if;
        end if;

      end if; -- reset / normal operation

      -- -----------------------------------------------------------------------
      -- Outputs (always evaluated with current registered signal values)
      -- -----------------------------------------------------------------------

      -- PLL bypass: driven directly from the registered pll_on flag
      if pll_on = '1' then
        CPU_PLL_BYPASS <= '1';
        DBG            <= '1';
      else
        CPU_PLL_BYPASS <= '0';
        DBG            <= '0';
      end if;

      -- CPU_RESET: 3-phase drive, identical behaviour to GliGli's original.
      --   Phase 1 [TIME_RESET_START, TIME_RESET_END)  : pull low  (glitch pulse)
      --   Phase 2 [TIME_RESET_END,   TIME_BYPASS_END) : drive high (hold CPU running)
      --   Phase 3 otherwise                           : Hi-Z (passive)
      if (cnt_run = '1') and
         (to_integer(cnt) >= TIME_RESET_START) and
         (to_integer(cnt) <  TIME_RESET_END) then
        CPU_RESET <= '0';
      elsif (cnt_run = '1') and
            (to_integer(cnt) >= TIME_RESET_END) and
            (to_integer(cnt) <  TIME_BYPASS_END) then
        CPU_RESET <= '1';
      else
        CPU_RESET <= 'Z';
      end if;

    end if; -- rising_edge(CLK)
  end process;

end counter;

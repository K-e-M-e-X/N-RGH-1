THIS IS IN BETA!!

N-RGH1
An experimental update to GliGLi's RGH 1 for split-CB Xbox 360 phat consoles, with the goal of bringing back deterministic, repeatable non tuning RGH glitching to phat consoles by replacing the patched POST glitch anchor with Balika 011's NandChipEnableGlitch (adapted to phat consoles).

The current implementation uses NAND_CE# edge timing as its synchronization reference and drives the CPU reset / PLL-bypass signals. It removes the original patched POST-based approach in favor of NAND_CE#-based timing.
The status of this project is VERY experimental. “Deterministic” describes the project's ultimate design goal, not a result guaranteed by this repository. Compatibility, timing repeatability, and successful glitching must be validated on the intended console revisions (Falcon and Jasper and maybe Zephyr). A successful compile only proves that the .bat file produced programmable xsvf files; it does not prove that the design works on your console revision.

Project goals:
  Adapt RGH 1.0 for split-CB phat Xbox 360 consoles.
  Use NAND_CE# timing rather than the original patched POST-based synchronization approach.
  Aim for repeatable, deterministic glitch behavior instead of relying on (potentially) inconsistent boot attempts that need tuning.
  Keep the raw VHD source and UCF source so the design can be inspected, modified, and built better by others (I'm not a very good coder).
  

  Credits:
  
  GliGLi and Tiros (for Rest_Glitch_Hack)

  Balika011 (for NandChipEnableGlitch

  K-e-M-e-X (The merger of GliGLi and Trios's RGH 1 and Balika011's NandChipEnableGlitch)

  and my good friend (for beleving in my badshit insane idea)

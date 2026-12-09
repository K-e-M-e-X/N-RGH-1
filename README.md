N-RGH1
An experimental update to GliGLi's original RGH 1 for split-CB Xbox 360 phat consoles

The status of this project is VERY experimental. “Deterministic” describes the project's ultimate design goal, not a result guaranteed by this repository. Compatibility, timing repeatability, and successful glitching must be validated on the intended console revisions (Falcon and Jasper and maybe Zephyr). A successful compile only proves that the .bat file produced programmable xsvf files; it does not prove that the design works on your console revision.

The project's goals:
  Adapts RGH 1.0 for split-CB phat Xbox 360 consoles.
  Use NAND_CE timing rather than the original (patched) POST-based synchronization approach (yes i know it's worse but the post codes we're patched out on all phat split-CBs sue me).
  Keep the raw VHD source and UCF source on github so the design can be inspected, modified, and built better by others (I'm not a very good coder so I had to slop a little bit).
  

  Credits:
  
  GliGLi and Tiros (for Rest_Glitch_Hack)

  Balika011 (for NandChipEnableGlitch)

  K-e-M-e-X (The merger of GliGLi and Trios's RGH 1 and Balika011's NandChipEnableGlitch)

  and my good friend (for beleving in my badshit insane idea)

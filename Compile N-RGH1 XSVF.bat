@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem Relaunch in a persistent command window when double-clicked.
rem The /k window remains open even if an early command reports an error.
if /i "%~1"=="__BUILD_RUNNING__" goto :run_build
start "Xilinx ISE 14.7 - RGH XSVF Build" "%ComSpec%" /k call "%~f0" __BUILD_RUNNING__
if errorlevel 1 echo ERROR: Could not open the persistent build window.
if errorlevel 1 pause
exit /b

:run_build
shift

 title Xilinx ISE 14.7 - Full VHDL to XSVF Build

rem ------------------------------------------------------------
rem Configuration
rem ------------------------------------------------------------
set "ISE_ROOT=K:\Xilinx\14.7"
set "DEVICE=xc2c64a-7-vq44"
set "TOP=main"
set "UCF_FILE=main.ucf"
set "WORKDIR=%~dp0"
set "SETTINGS=%ISE_ROOT%\ISE_DS\settings64.bat"
set "BUILD_LOG=%WORKDIR%build_all.log"

cd /d "%WORKDIR%"
if errorlevel 1 goto :bad_workdir

>"%BUILD_LOG%" echo Xilinx ISE 14.7 full build log
>>"%BUILD_LOG%" echo Working folder: %WORKDIR%
>>"%BUILD_LOG%" echo Target device: %DEVICE%

 echo.
echo ============================================================
echo   XILINX ISE 14.7 - FULL VHDL TO XSVF BUILD
echo ============================================================
echo Working folder: %WORKDIR%
echo Target device : %DEVICE%
echo.

rem Find the VHDL file. The expected current filename is main (1).VHD.
set "VHDL_FILE="
if exist "main (1).VHD" set "VHDL_FILE=main (1).VHD"
if not defined VHDL_FILE if exist "main.vhd" set "VHDL_FILE=main.vhd"
if not defined VHDL_FILE if exist "main.VHD" set "VHDL_FILE=main.VHD"
if not defined VHDL_FILE goto :missing_vhdl
if not exist "%UCF_FILE%" goto :missing_ucf
if not exist "%SETTINGS%" goto :missing_settings

 echo VHDL source: %VHDL_FILE%
echo UCF file   : %UCF_FILE%
echo.

 echo [1/6] Loading Xilinx ISE environment...
call "%SETTINGS%"

where xst.exe >nul 2>&1
if errorlevel 1 goto :missing_xst
where ngdbuild.exe >nul 2>&1
if errorlevel 1 goto :missing_ngdbuild
where cpldfit.exe >nul 2>&1
if errorlevel 1 goto :missing_cpldfit
where hprep6.exe >nul 2>&1
if errorlevel 1 goto :missing_hprep6
where impact.exe >nul 2>&1
if errorlevel 1 goto :missing_impact

rem Remove old outputs so an earlier build cannot be mistaken for this run.
for %%F in (main.ngc main.ngd main.bld main.vm6 main.rpt main.jed main.xsvf main.syr main.prj main.xst main.lso main_impact_script.txt 01_xst.log 02_ngdbuild.log 03_cpldfit.log 04_hprep6.log 05_impact.log) do if exist "%%F" del /q "%%F" >nul 2>&1

rem Create XST project and options files.
echo vhdl work "%VHDL_FILE%">"main.prj"
echo run>"main.xst"
echo -ifn main.prj>>"main.xst"
echo -ifmt mixed>>"main.xst"
echo -ofn main>>"main.xst"
echo -ofmt NGC>>"main.xst"
echo -p %DEVICE%>>"main.xst"
echo -top %TOP%>>"main.xst"

 echo [2/6] Synthesizing VHDL with XST...
echo     Log: 01_xst.log
xst -ifn "main.xst" -ofn "main.syr" >"01_xst.log" 2>&1
type "01_xst.log" >>"%BUILD_LOG%"
if errorlevel 1 goto :xst_failed
if not exist "main.ngc" goto :xst_no_output
for %%F in (main.ngc) do if %%~zF EQU 0 goto :xst_empty
 echo     OK: main.ngc created.

 echo [3/6] Running NGDBuild with main.ucf...
echo     Log: 02_ngdbuild.log
ngdbuild -verbose -p %DEVICE% -uc "%UCF_FILE%" "main.ngc" >"02_ngdbuild.log" 2>&1
type "02_ngdbuild.log" >>"%BUILD_LOG%"
if errorlevel 1 goto :ngdbuild_failed
if not exist "main.ngd" goto :ngdbuild_no_output
for %%F in (main.ngd) do if %%~zF EQU 0 goto :ngdbuild_empty
 echo     OK: main.ngd created.

 echo [4/6] Fitting design with CPLDFit...
echo     Log: 03_cpldfit.log
cpldfit "main.ngd" -p %DEVICE% >"03_cpldfit.log" 2>&1
type "03_cpldfit.log" >>"%BUILD_LOG%"
if errorlevel 1 goto :cpldfit_failed
if not exist "main.vm6" goto :cpldfit_no_output
 echo     OK: main.vm6 created.
if exist "main.rpt" (
    echo     Fitter report: main.rpt
    findstr /i /c:"Removing unused input" /c:"has been minimized" "main.rpt" >nul
    if not errorlevel 1 echo     WARNING: report contains signal-removal/minimization messages; inspect main.rpt.
) else (
    echo     WARNING: main.rpt was not created.
)

 echo [5/6] Generating JEDEC file with hprep6...
echo     Log: 04_hprep6.log
hprep6 -i "main.vm6" >"04_hprep6.log" 2>&1
type "04_hprep6.log" >>"%BUILD_LOG%"
if errorlevel 1 goto :hprep_failed
if not exist "main.jed" goto :hprep_no_output
for %%F in (main.jed) do if %%~zF EQU 0 goto :hprep_empty
 echo     OK: main.jed created.

 echo [6/6] Generating XSVF with iMPACT...
echo     Log: 05_impact.log
>"main_impact_script.txt" echo setMode -bs
>>"main_impact_script.txt" echo addDevice -p 1 -file "main.jed"
>>"main_impact_script.txt" echo setCable -port xsvf -file "main.xsvf"
>>"main_impact_script.txt" echo program -e -v -p 1
>>"main_impact_script.txt" echo closeCable
>>"main_impact_script.txt" echo quit

impact -batch "main_impact_script.txt" >"05_impact.log" 2>&1
type "05_impact.log" >>"%BUILD_LOG%"
if not exist "main.xsvf" goto :impact_no_output
for %%F in (main.xsvf) do if %%~zF EQU 0 goto :impact_empty
 echo     OK: main.xsvf created.

 echo.
echo ============================================================
echo BUILD PIPELINE COMPLETED
echo ============================================================
echo Output: %WORKDIR%main.xsvf
echo.
echo Generated files:
for %%F in (main.ngc main.ngd main.vm6 main.jed main.xsvf) do for %%G in ("%%F") do echo   %%F - %%~zG bytes
echo.
echo Logs: 01_xst.log, 02_ngdbuild.log, 03_cpldfit.log,
echo       04_hprep6.log, 05_impact.log, and main.rpt
echo.
echo IMPORTANT: File generation does not validate RGH timing or prove the design works.
echo Do not use placeholder timing values for an actual console glitch attempt.
echo Confirm the physical CPLD matches %DEVICE% before programming.
echo.
pause
exit /b 0

:missing_vhdl
echo ERROR: Could not find main (1).VHD, main.vhd, or main.VHD.
goto :fail
:missing_ucf
echo ERROR: Could not find %UCF_FILE% beside this batch file.
goto :fail
:missing_settings
echo ERROR: Could not find %SETTINGS%.
goto :fail
:missing_xst
echo ERROR: xst.exe was not found after loading settings64.bat.
goto :fail
:missing_ngdbuild
echo ERROR: ngdbuild.exe was not found after loading settings64.bat.
goto :fail
:missing_cpldfit
echo ERROR: cpldfit.exe was not found after loading settings64.bat.
goto :fail
:missing_hprep6
echo ERROR: hprep6.exe was not found after loading settings64.bat.
goto :fail
:missing_impact
echo ERROR: impact.exe was not found after loading settings64.bat.
goto :fail
:xst_failed
echo ERROR: XST failed. See 01_xst.log.
goto :fail
:xst_no_output
echo ERROR: XST did not create main.ngc. See 01_xst.log.
goto :fail
:xst_empty
echo ERROR: main.ngc is empty.
goto :fail
:ngdbuild_failed
echo ERROR: NGDBuild failed. See 02_ngdbuild.log.
goto :fail
:ngdbuild_no_output
echo ERROR: NGDBuild did not create main.ngd. See 02_ngdbuild.log.
goto :fail
:ngdbuild_empty
echo ERROR: main.ngd is empty.
goto :fail
:cpldfit_failed
echo ERROR: CPLDFit failed. See 03_cpldfit.log.
goto :fail
:cpldfit_no_output
echo ERROR: CPLDFit did not create main.vm6. See 03_cpldfit.log.
goto :fail
:hprep_failed
echo ERROR: hprep6 failed. See 04_hprep6.log.
goto :fail
:hprep_no_output
echo ERROR: hprep6 did not create main.jed. See 04_hprep6.log.
goto :fail
:hprep_empty
echo ERROR: main.jed is empty.
goto :fail
:impact_no_output
echo ERROR: iMPACT did not create main.xsvf. See 05_impact.log.
goto :fail
:impact_empty
echo ERROR: main.xsvf is empty.
goto :fail
:bad_workdir
echo ERROR: Could not switch to the batch file's folder.
goto :fail

:fail
echo.
echo ============================================================
echo BUILD FAILED - window will remain open.
echo ============================================================
echo Review the stage log named in the error above.
echo No hardware is programmed by this batch file.
echo.
pause
exit /b 1

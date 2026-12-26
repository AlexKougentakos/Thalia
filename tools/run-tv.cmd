@echo off
rem Windows entry point for run-tv.sh: plain "bash" can be the one from WSL, so use Git Bash by path.
"C:\Program Files\Git\bin\bash.exe" "%~dp0run-tv.sh" %*

@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0verify_android_artifact.ps1" %*

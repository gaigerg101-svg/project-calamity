param([string]$Until = "2026-11-28 21:45")
# Run 54 lead: keeps the PC awake while the run works (it slept 15:33-17:48, two hours after GG's last input). No power setting is changed:
# the request lives only as long as this process (ES_CONTINUOUS | ES_SYSTEM_REQUIRED); it ends by itself at -Until. Stop: by its exact PID.
Add-Type -Namespace R54 -Name Awake -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[void][R54.Awake]::SetThreadExecutionState([uint32]2147483649)
while ((Get-Date) -lt [datetime]$Until) { Start-Sleep -Seconds 30; [void][R54.Awake]::SetThreadExecutionState([uint32]2147483649) }

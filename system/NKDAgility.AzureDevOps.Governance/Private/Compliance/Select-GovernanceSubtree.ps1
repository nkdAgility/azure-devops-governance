function Select-GovernanceSubtree {
    <#
        .SYNOPSIS
        Slices the resolved model down to one node and everything it governs:
        the node's team plus every descendant team (codePath prefix), the area
        subtree under the node's home path, the repos those teams own, and the
        program-wide tag taxonomy (tags are program policy, so they pass
        through whole). scope:future entries are excluded, matching what apply
        and audit can see (ADR-004).

        Used by preflight to evaluate a single incoming team, and the natural
        building block for per-owner finding routing later.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object]$Resolved,
        [Parameter(Mandatory)][string]$Code
    )

    $root = @($Resolved.teams | Where-Object { $_.codePath -eq $Code })
    if ($root.Count -eq 0) {
        # A sideload area with a `short:` has a code but no team of its own: it
        # is a second board area of the teams that sideload it. Preflight can
        # still evaluate it (an incoming area that lands there), so the slice is
        # that area's subtree, the sideloading teams (whose authored people are
        # the ones who will work there) and the repos authored on that area.
        $area = @($Resolved.areaPaths | Where-Object { $_.code -eq $Code })
        if ($area.Count -gt 0) {
            $targetRoot = [string]$area[0].path
            $loaders    = @($area[0].sideload | Where-Object { $_ })
            return @{
                Code       = $Code
                TargetRoot = $targetRoot
                Teams      = @($Resolved.teams | Where-Object { $_.scope -ne 'future' -and $_.codePath -in $loaders })
                AreaPaths  = @($Resolved.areaPaths | Where-Object { $_.path -eq $targetRoot -or $_.path -like "$targetRoot\*" })
                Repos      = @($Resolved.repos | Where-Object { $_ -and ($_.areaPath -eq $targetRoot -or $_.areaPath -like "$targetRoot\*") })
                Tags       = $Resolved.tags
            }
        }
        $known = @($Resolved.teams | Where-Object { $_.codePath } | ForEach-Object { $_.codePath }) +
                 @($Resolved.areaPaths | Where-Object { $_.code } | ForEach-Object { $_.code })
        throw "No node with code '$Code' in the resolved model. Known codes: $(($known | Sort-Object -Unique) -join ', ')"
    }
    $root = $root[0]
    if ($root.scope -eq 'future') {
        throw "Node '$Code' is scope:future — invisible to compliance (ADR-004). Remove the flag when it enters active migration."
    }

    $teams = @($Resolved.teams | Where-Object {
        $_.scope -ne 'future' -and ($_.codePath -eq $Code -or $_.codePath -like "$Code-*") })
    $teamCodes = @($teams | ForEach-Object { $_.codePath })

    $targetRoot = [string]$root.defaultAreaPath
    if (-not $targetRoot) { throw "Node '$Code' has no defaultAreaPath in the resolved model — rebuild." }

    $areaPaths = @($Resolved.areaPaths | Where-Object {
        $_.path -eq $targetRoot -or $_.path -like "$targetRoot\*" })

    $repos = @($Resolved.repos | Where-Object { $_ -and $_.owner -in $teamCodes })

    return @{
        Code       = $Code
        TargetRoot = $targetRoot
        Teams      = $teams
        AreaPaths  = $areaPaths
        Repos      = $repos
        Tags       = $Resolved.tags
    }
}

function ConvertTo-GovernanceTagMap {
    <#
        .SYNOPSIS
        Flattens a migration tag map (sources.yaml `tagMigration:`) into
        source tag -> @{ to; mapping }. The file's shape:

          approved:
            TARGET-TAG:
              synonyms: [Old tag, Other]   # decided: these become TARGET-TAG
              proposed: [old-tag]          # proposed, not yet confirmed
          retire: [Old tag]                # dropped, no replacement

        Other top-level keys (notes, a list of tags still to decide) are
        ignored. Keys compare case-insensitively, as Azure DevOps tags do. A
        source tag given two different destinations is an authoring error.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()][object]$Map,
        [string]$Path = 'tagMigration'
    )
    $out = @{}
    if (-not $Map) { return $out }
    $put = {
        param($from, $to, $mapping)
        $from = ([string]$from).Trim()
        if (-not $from) { return }
        if ($out.ContainsKey($from) -and $out[$from].to -ne $to) {
            throw "${Path}: source tag '$from' maps to both '$($out[$from].to)' and '$to'"
        }
        if (-not $out.ContainsKey($from) -or $mapping -eq 'decided') { $out[$from] = [ordered]@{ to = $to; mapping = $mapping } }
    }
    if ($Map.approved) {
        foreach ($to in @($Map.approved.Keys)) {
            $e = $Map.approved[$to]
            if (-not $e) { continue }
            foreach ($s in @($e.synonyms)) { & $put $s ([string]$to) 'decided' }
            foreach ($s in @($e.proposed)) { & $put $s ([string]$to) 'proposed' }
        }
    }
    foreach ($s in @($Map.retire)) { & $put $s '' 'retire' }
    return $out
}

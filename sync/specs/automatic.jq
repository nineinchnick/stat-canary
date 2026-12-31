# Use only with a connector supporting pageStart and lastPagePath.
.paths |= with_entries(
  if .value.get["x-trino"].resultsPath == "results" and any(.value.get.parameters[]?; .name == "page") then
    .value.get |= (
      (.parameters[] | select(.name == "page")) |= del(.required)
      | .["x-trino"] += {pageParam: "page", pageStart: 0, limitParam: "page-size", totalResultsPath: "totalRecords"}
    )
  elif (.key | startswith("/api/variable/")) and .value.get["x-trino"].resultsPath == "data" then
    (if any(.value.get.parameters[]; .name == "numer-strony") then
      {pageParam: "numer-strony", limitParam: "ile-na-stronie"}
    else
      {pageParam: "page", limitParam: "page-size"}
    end) as $paging
    | .value.get |= (
      (.parameters[] | select(.name == $paging.pageParam)) |= del(.required)
      | .["x-trino"] += ($paging + {pageStart: 0, lastPagePath: "page-count"})
    )
  else . end
)

package locales

import "embed"

// FS embeds the canonical zh-CN, en-US and es-ES JSON message catalogs (including
// $comment translator context and $params metadata) for CLI scaffolding
// (`reims-go plugin locale init`) and static validation (`locale check`).
//
//go:embed zh-CN/*.json en-US/*.json es-ES/*.json
var FS embed.FS

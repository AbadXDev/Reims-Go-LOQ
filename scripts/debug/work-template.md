# {{TITLE}}

## Objetivo

## Contexto y material de referencia

## Alcance (incluido lo que no se hará)

## Propiedad y contratos

## Medición y fuentes de evidencia

Los valores medidos y el resumen de conclusiones se registran en el bloque `work` superior; aquí se explican las rutas de registros y capturas, y el método de reproducción.

## Aceptación

## Entrega entre agentes

## Registro de verificación

## Retiro

- [ ] Las sondas que merecen conservarse ya se consolidaron como `*_test.go` o como scripts formales en `scripts/`
- [ ] La documentación permanente que debe sincronizarse (`CHANGELOG.md`, `docs/`, etc.) ya está actualizada y no contiene el ID de este ticket de trabajo
- [ ] Cada medición tiene un destino claro (`code`, `test`, `comment`, `doc` o `none`)
- [ ] `node scripts/debug/check.mjs` pasa y el registro de verificación está completo
- [ ] Este directorio ya fue eliminado con `node scripts/debug/work.mjs close {{ID}}`

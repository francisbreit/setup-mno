---
title: Laboratorio Local Windows WSL2
description: Prueba Setup MNO gratis en tu PC Windows 10/11 con WSL2 y Docker Desktop antes de contratar un VPS.
---

## ¿Por qué usar un laboratorio local en WSL2?

**Setup MNO** mantiene paridad 1:1 para entornos **Windows 10/11 + WSL2 + Docker Desktop**, permitiéndote validar stacks y actualizaciones antes de pasar a producción.

## Requisitos

1. **Windows 10/11** con **WSL2** habilitado (`wsl --install -d Ubuntu-24.04`).
2. **Docker Desktop** instalado con integración WSL2 activada para tu distribución Ubuntu (`Settings -> Resources -> WSL Integration`).

## Cómo empezar

Abre tu terminal Ubuntu en WSL2 como root (`sudo -i` o `wsl -u root`) y ejecuta:

```bash
curl -fsSL https://raw.githubusercontent.com/francisbreit/setup-mno/master/install.sh | bash
```

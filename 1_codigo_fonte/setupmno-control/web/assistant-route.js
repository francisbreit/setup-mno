(function initializeAssistantRouteMetadata(global) {
  "use strict";

  const specialists = Object.freeze({
    fleet_commander: "Comandante de Frota MNO",
    security_reviewer: "Revisor de segurança",
    troubleshooting_specialist: "Especialista em troubleshooting",
    capacity_planner: "Planejador de capacidade",
    blueprint_architect: "Arquiteto de Blueprints",
    integration_architect: "Arquiteto de integrações",
    solution_architect: "Mestre de deploys e soluções",
    setup_specialist: "Especialista em setups",
    infrastructure_diagnostician: "Mestre de operação e infraestrutura",
    scope_guard: "Guardião de escopo"
  });
  const risks = Object.freeze({ low: "baixo", medium: "médio", high: "alto" });
  const profiles = Object.freeze({
    direct_overview: "Explicação direta",
    guided_decision: "Decisão guiada",
    catalog_inventory: "Inventário canônico",
    technical_diagnosis: "Análise técnica",
    guided_architecture: "Arquitetura guiada",
    risk_review: "Revisão de risco",
    safe_redirect: "Redirecionamento seguro"
  });
  const semver = /^\d+\.\d+\.\d+$/;

  function trRoute(key, ptFallback) {
    if (global.SetupMNOI18n && typeof global.SetupMNOI18n.t === "function") {
      return global.SetupMNOI18n.t(key, ptFallback);
    }
    return ptFallback;
  }

  function specialistLabel(value) {
    const pt = specialists[value];
    if (!pt) return trRoute("route.specialist.unknown", "Especialista não identificado");
    return trRoute(`route.specialist.${value}`, pt);
  }

  function riskLabel(value) {
    const pt = risks[value];
    if (!pt) return trRoute("route.risk.unknown", "não informado");
    return trRoute(`route.risk.${value}`, pt);
  }

  function snapshot(route) {
    if (!route || typeof route !== "object") return null;
    const specialist = String(route.specialist || "");
    if (!specialists[specialist]) return null;
    const specialistName = specialistLabel(specialist);
    const risk = String(route.riskLevel || "");
    const promptVersion = String(route.promptVersion || "");
    const responseContractVersion = String(route.responseContractVersion || "");
    const responseProfile = String(route.responseProfile || "");
    if (!risks[risk] || !profiles[responseProfile] ||
        !semver.test(promptVersion) || !semver.test(responseContractVersion)) return null;
    return Object.freeze({
      specialist,
      specialistName,
      risk,
      riskName: riskLabel(risk),
      responseProfile,
      responseProfileName: trRoute(`route.profile.${responseProfile}`, profiles[responseProfile]),
      promptVersion,
      responseContractVersion
    });
  }

  global.SetupMNOAssistantRoute = Object.freeze({ snapshot, specialistLabel, riskLabel });
})(globalThis);

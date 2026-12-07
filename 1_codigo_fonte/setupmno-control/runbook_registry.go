package main

import (
	"errors"
	"fmt"
	"net/http"
	"strings"
)

const (
	runbookRegistryVersion  = "1.0.0"
	runbookRegistryMaturity = "beta"
)

type homologatedRunbook struct {
	ID                 string   `json:"id"`
	Version            string   `json:"version"`
	Title              string   `json:"title"`
	Scope              string   `json:"scope"`
	MinimumPlan        string   `json:"minimumPlan"`
	Compatibility      []string `json:"compatibility"`
	PreChecks          []string `json:"preChecks"`
	DryRun             string   `json:"dryRun"`
	HumanConfirmation  string   `json:"humanConfirmation"`
	TimeoutSeconds     int      `json:"timeoutSeconds"`
	PostChecks         []string `json:"postChecks"`
	AuditEvent         string   `json:"auditEvent"`
	Rollback           string   `json:"rollback"`
	ExecutionMode      string   `json:"executionMode"`
	HandoffAction      string   `json:"handoffAction"`
	MutatesState       bool     `json:"mutatesState"`
	RequiresBackup     bool     `json:"requiresBackup"`
	AllowsParameters   bool     `json:"allowsParameters"`
	AutomaticExecution bool     `json:"automaticExecution"`
	HomologationStatus string   `json:"homologationStatus"`
	TestedEnvironments []string `json:"testedEnvironments"`
}

type runbookRecommendation struct {
	SchemaVersion      int                 `json:"schemaVersion"`
	RegistryVersion    string              `json:"registryVersion"`
	Maturity           string              `json:"maturity"`
	Status             string              `json:"status"`
	Reason             string              `json:"reason"`
	AutomaticExecution bool                `json:"automaticExecution"`
	FreeCommandAllowed bool                `json:"freeCommandAllowed"`
	Runbook            *homologatedRunbook `json:"runbook,omitempty"`
}

var homologatedRunbooks = []homologatedRunbook{
	{
		ID: "sre-evidence-collection", Version: "1.0.0", Title: "Coleta determinística de evidências",
		Scope:       "Coletar evidências sanitizadas quando o plano consultivo não possui cobertura suficiente.",
		MinimumPlan: "free", Compatibility: []string{"wsl2-amd64", "vps-amd64", "vps-arm64"},
		PreChecks:         []string{"Confirmar sessão administrativa autenticada.", "Confirmar que o Docker responde em modo somente leitura."},
		DryRun:            "Não se aplica: o runbook é somente leitura e não altera o servidor.",
		HumanConfirmation: "Obrigatória antes de abrir o Terminal Seguro.", TimeoutSeconds: 900,
		PostChecks: []string{"Validar o resumo sanitizado.", "Manter falhas e cobertura parcial visíveis."},
		AuditEvent: "sre_audit_requested", Rollback: "Não se aplica: nenhuma mudança de estado é autorizada.",
		ExecutionMode: "secure-terminal-handoff", HandoffAction: "sre",
		HomologationStatus: "homologated", TestedEnvironments: []string{"wsl2-amd64", "vps-arm64"},
	},
	{
		ID: "swarm-health-triage", Version: "1.0.0", Title: "Triagem de saúde do Docker Swarm",
		Scope:       "Reunir sinais agregados de serviços, recursos e motores SRE sem reiniciar ou atualizar containers.",
		MinimumPlan: "free", Compatibility: []string{"wsl2-amd64", "vps-amd64", "vps-arm64"},
		PreChecks:         []string{"Confirmar sessão administrativa autenticada.", "Confirmar que o Swarm está acessível."},
		DryRun:            "A própria execução é somente leitura; nenhum comando de correção integra este runbook.",
		HumanConfirmation: "Obrigatória antes de abrir o Terminal Seguro.", TimeoutSeconds: 900,
		PostChecks: []string{"Conferir cobertura dos três motores.", "Revisar limitações antes de concluir a causa."},
		AuditEvent: "sre_audit_requested", Rollback: "Não se aplica: nenhuma mudança de estado é autorizada.",
		ExecutionMode: "secure-terminal-handoff", HandoffAction: "sre",
		HomologationStatus: "homologated", TestedEnvironments: []string{"wsl2-amd64", "vps-arm64"},
	},
	{
		ID: "security-baseline-review", Version: "1.0.0", Title: "Revisão da linha de base de segurança",
		Scope:       "Executar Trivy, Lynis e Docker Bench e produzir somente contagens sanitizadas com validade de 24 horas.",
		MinimumPlan: "free", Compatibility: []string{"wsl2-amd64", "vps-amd64", "vps-arm64"},
		PreChecks:         []string{"Confirmar sessão administrativa autenticada.", "Aceitar os limites de cobertura do ambiente."},
		DryRun:            "Não se aplica: os motores são executados em modo somente leitura.",
		HumanConfirmation: "Obrigatória antes de abrir o Terminal Seguro.", TimeoutSeconds: 900,
		PostChecks: []string{"Verificar motores sem falha.", "Distinguir aviso de vulnerabilidade confirmada."},
		AuditEvent: "sre_audit_requested", Rollback: "Não se aplica: nenhuma correção é executada.",
		ExecutionMode: "secure-terminal-handoff", HandoffAction: "sre",
		HomologationStatus: "homologated", TestedEnvironments: []string{"wsl2-amd64", "vps-arm64"},
	},
	{
		ID: "resilience-backup-audit", Version: "1.0.0", Title: "Auditoria de resiliência e backup",
		Scope:       "Verificar integridade e idade de dumps do PostgreSQL e volumes Docker sem expor credenciais.",
		MinimumPlan: "free", Compatibility: []string{"wsl2-amd64", "vps-amd64", "vps-arm64"},
		PreChecks:         []string{"Confirmar sessão administrativa autenticada.", "Confirmar acesso somente leitura aos metadados de backup."},
		DryRun:            "Não se aplica: a checagem é consultiva e somente leitura.",
		HumanConfirmation: "Obrigatória antes de abrir o Terminal Seguro.", TimeoutSeconds: 900,
		PostChecks: []string{"Validar lista de backups encontrados.", "Registrar idade e status dos volumes."},
		AuditEvent: "sre_audit_requested", Rollback: "Não se aplica: nenhuma alteração é feita no disco.",
		ExecutionMode: "secure-terminal-handoff", HandoffAction: "sre",
		HomologationStatus: "homologated", TestedEnvironments: []string{"wsl2-amd64", "vps-arm64"},
	},
	{
		ID: "resilience-recovery-checklist", Version: "1.0.0", Title: "Guia de restauração e rollback de dados",
		Scope:       "Checklist consultivo e ordenado de recuperação de estado e rollback seguro por aplicação.",
		MinimumPlan: "free", Compatibility: []string{"wsl2-amd64", "vps-amd64", "vps-arm64"},
		PreChecks:         []string{"Confirmar sessão administrativa autenticada.", "Identificar o tipo de persistência da aplicação."},
		DryRun:            "Não se aplica: guia consultivo estruturado.",
		HumanConfirmation: "Obrigatória antes de abrir o Terminal Seguro.", TimeoutSeconds: 900,
		PostChecks: []string{"Conferir integridade do banco restaurado.", "Validar comunicação dos serviços dependentes."},
		AuditEvent: "sre_audit_requested", Rollback: "Não se aplica: execução assistida pelo operador.",
		ExecutionMode: "secure-terminal-handoff", HandoffAction: "sre",
		HomologationStatus: "homologated", TestedEnvironments: []string{"wsl2-amd64", "vps-arm64"},
	},
}

func findHomologatedRunbook(id string) *homologatedRunbook {
	for _, item := range homologatedRunbooks {
		if item.ID == id {
			copy := item
			return &copy
		}
	}
	return nil
}

func buildRunbookRecommendation(route assistantRoute, plan consultativePlan) runbookRecommendation {
	return buildRunbookRecommendationForLanguage(route, plan, "pt-BR")
}

func localizeHomologatedRunbook(item homologatedRunbook, lang string) homologatedRunbook {
	switch normalizeLanguageCode(lang) {
	case "en":
		item.DryRun = "Read-only runbook; no correction or state mutation is executed."
		item.HumanConfirmation = "Mandatory before opening the Secure Terminal."
		item.Rollback = "Not applicable: read-only verification."
		switch item.ID {
		case "sre-evidence-collection":
			item.Title = "Deterministic evidence collection"
			item.Scope = "Collect sanitized evidence when the advisory plan lacks sufficient coverage."
			item.PreChecks = []string{"Confirm authenticated admin session.", "Confirm Docker responds in read-only mode."}
			item.PostChecks = []string{"Validate the sanitized summary.", "Keep failures and partial coverage visible."}
		case "swarm-health-triage":
			item.Title = "Docker Swarm health triage"
			item.Scope = "Gather aggregated service, resource, and SRE signals without restarting or updating containers."
			item.PreChecks = []string{"Confirm authenticated admin session.", "Confirm Swarm is reachable."}
			item.PostChecks = []string{"Verify all three engines.", "Review limitations before concluding root cause."}
		case "security-baseline-review":
			item.Title = "Security baseline review"
			item.Scope = "Run Trivy, Lynis, and Docker Bench to produce sanitized counts valid for 24 hours."
			item.PreChecks = []string{"Confirm authenticated admin session.", "Accept environment coverage limits."}
			item.PostChecks = []string{"Check engines without failures.", "Distinguish warnings from confirmed vulnerabilities."}
		case "resilience-backup-audit":
			item.Title = "Resilience and backup audit"
			item.Scope = "Check PostgreSQL dump and Docker volume metadata without exposing credentials."
			item.PreChecks = []string{"Confirm authenticated admin session.", "Confirm read-only access to backup metadata."}
			item.PostChecks = []string{"Validate discovered backups.", "Record volume age and status."}
		case "resilience-recovery-checklist":
			item.Title = "Data recovery and rollback guide"
			item.Scope = "Ordered advisory checklist for state recovery and safe per-app rollback."
			item.PreChecks = []string{"Confirm authenticated admin session.", "Identify application persistence type."}
			item.PostChecks = []string{"Verify restored database integrity.", "Validate dependent service connectivity."}
		}
	case "es":
		item.DryRun = "Runbook de solo lectura; no ejecuta correcciones ni modifica el estado."
		item.HumanConfirmation = "Obligatoria antes de abrir el Terminal Seguro."
		item.Rollback = "No aplica: verificación de solo lectura."
		switch item.ID {
		case "sre-evidence-collection":
			item.Title = "Recopilación determinística de evidencias"
			item.Scope = "Recopilar evidencias sanitizadas cuando el plan consultivo no tiene cobertura suficiente."
			item.PreChecks = []string{"Confirmar sesión administrativa autenticada.", "Confirmar que Docker responde en modo solo lectura."}
			item.PostChecks = []string{"Validar el resumen sanitizado.", "Mantener fallos y cobertura parcial visibles."}
		case "swarm-health-triage":
			item.Title = "Triaje de salud de Docker Swarm"
			item.Scope = "Reunir señales agregadas de servicios, recursos y motores SRE sin reiniciar ni actualizar contenedores."
			item.PreChecks = []string{"Confirmar sesión administrativa autenticada.", "Confirmar que Swarm está accesible."}
			item.PostChecks = []string{"Verificar cobertura de los tres motores.", "Revisar limitaciones antes de concluir la causa."}
		case "security-baseline-review":
			item.Title = "Revisión de línea base de seguridad"
			item.Scope = "Ejecutar Trivy, Lynis y Docker Bench y producir solo conteos sanitizados válidos por 24 horas."
			item.PreChecks = []string{"Confirmar sesión administrativa autenticada.", "Aceptar los límites de cobertura del entorno."}
			item.PostChecks = []string{"Verificar motores sin fallos.", "Distinguir advertencia de vulnerabilidad confirmada."}
		case "resilience-backup-audit":
			item.Title = "Auditoría de resiliencia y respaldo"
			item.Scope = "Verificar integridad y antigüedad de dumps de PostgreSQL y volúmenes Docker sin exponer credenciales."
			item.PreChecks = []string{"Confirmar sesión administrativa autenticada.", "Confirmar acceso solo lectura a metadatos de respaldo."}
			item.PostChecks = []string{"Validar lista de respaldos encontrados.", "Registrar antigüedad y estado de los volúmenes."}
		case "resilience-recovery-checklist":
			item.Title = "Guía de restauración y rollback de datos"
			item.Scope = "Checklist consultivo ordenado para recuperación de estado y rollback seguro por aplicación."
			item.PreChecks = []string{"Confirmar sesión administrativa autenticada.", "Identificar el tipo de persistencia de la aplicación."}
			item.PostChecks = []string{"Verificar integridad de la base restaurada.", "Validar comunicación de servicios dependientes."}
		}
	}
	return item
}

func buildRunbookRecommendationForLanguage(route assistantRoute, plan consultativePlan, lang string) runbookRecommendation {
	normLang := normalizeLanguageCode(lang)
	recommendation := runbookRecommendation{
		SchemaVersion: 1, RegistryVersion: runbookRegistryVersion, Maturity: runbookRegistryMaturity,
		Status: "unavailable",
		Reason: trLang(normLang, "Nenhum runbook homologado corresponde a esta orientação.", "No homologated runbook matches this guidance.", "Ningún runbook homologado corresponde a esta orientación."),
		AutomaticExecution: false, FreeCommandAllowed: false,
	}
	if route.Intent == "scope_redirect" {
		recommendation.Status = "not-applicable"
		recommendation.Reason = trLang(normLang, "A consulta está fora do escopo operacional; nenhum runbook foi selecionado.", "The query is outside operational scope; no runbook was selected.", "La consulta está fuera del alcance operativo; no se seleccionó ningún runbook.")
		return recommendation
	}

	selectedID := ""
	switch route.Intent {
	case "security_review":
		selectedID = "security-baseline-review"
	case "troubleshooting":
		selectedID = "swarm-health-triage"
	case "infrastructure_diagnosis", "capacity_planning":
		if plan.Status == "needs-evidence" {
			selectedID = "swarm-health-triage"
		}
	default:
		if plan.Status == "needs-evidence" {
			selectedID = "sre-evidence-collection"
		}
	}
	if selectedID == "" {
		return recommendation
	}
	recommendation.Status = "recommended"
	recommendation.Reason = trLang(normLang,
		"O roteador local encontrou um runbook fechado e somente leitura compatível com a evidência pendente.",
		"The local router found a closed, read-only runbook matching the pending evidence.",
		"El enrutador local encontró un runbook cerrado y de solo lectura compatible con la evidencia pendiente.",
	)
	if rb := findHomologatedRunbook(selectedID); rb != nil {
		localized := localizeHomologatedRunbook(*rb, normLang)
		recommendation.Runbook = &localized
	}
	return recommendation
}

func validateHomologatedRunbook(item homologatedRunbook) error {
	if strings.TrimSpace(item.ID) == "" || strings.TrimSpace(item.Version) == "" || strings.TrimSpace(item.Title) == "" ||
		strings.TrimSpace(item.Scope) == "" || strings.TrimSpace(item.MinimumPlan) == "" || item.TimeoutSeconds < 1 || item.TimeoutSeconds > 1800 {
		return errors.New("metadados do runbook inválidos")
	}
	if item.ExecutionMode != "secure-terminal-handoff" || item.HandoffAction != "sre" ||
		item.MutatesState || item.RequiresBackup || item.AllowsParameters || item.AutomaticExecution ||
		item.HomologationStatus != "homologated" {
		return errors.New("runbook fora da fronteira somente leitura homologada")
	}
	if hasEmptyOrDuplicate(item.Compatibility) || hasEmptyOrDuplicate(item.PreChecks) ||
		hasEmptyOrDuplicate(item.PostChecks) || hasEmptyOrDuplicate(item.TestedEnvironments) ||
		len(item.Compatibility) == 0 || len(item.PreChecks) == 0 || len(item.PostChecks) == 0 || len(item.TestedEnvironments) == 0 {
		return errors.New("listas do runbook inválidas")
	}
	for _, value := range []string{item.DryRun, item.HumanConfirmation, item.AuditEvent, item.Rollback} {
		if strings.TrimSpace(value) == "" {
			return errors.New("contrato do runbook incompleto")
		}
	}
	return nil
}

func validateRunbookRecommendation(value runbookRecommendation) error {
	if value.SchemaVersion != 1 || value.RegistryVersion != runbookRegistryVersion || value.Maturity != runbookRegistryMaturity {
		return errors.New("versão do registro de runbooks inválida")
	}
	if value.AutomaticExecution || value.FreeCommandAllowed {
		return errors.New("recomendação de runbook não pode autorizar execução automática ou comando livre")
	}
	if strings.TrimSpace(value.Reason) == "" {
		return errors.New("recomendação de runbook sem justificativa")
	}
	switch value.Status {
	case "recommended":
		if value.Runbook == nil {
			return errors.New("runbook recomendado ausente")
		}
		return validateHomologatedRunbook(*value.Runbook)
	case "unavailable", "not-applicable":
		if value.Runbook != nil {
			return fmt.Errorf("estado %s não pode selecionar runbook", value.Status)
		}
		return nil
	default:
		return errors.New("estado da recomendação de runbook inválido")
	}
}

func sendConsultativePlanAndRunbookSSE(w http.ResponseWriter, route assistantRoute, evidence consultativePlanEvidence) bool {
	return sendConsultativePlanAndRunbookSSEForLanguage(w, route, evidence, "pt-BR")
}

func sendConsultativePlanAndRunbookSSEForLanguage(w http.ResponseWriter, route assistantRoute, evidence consultativePlanEvidence, lang string) bool {
	normLang := normalizeLanguageCode(lang)
	plan := buildConsultativePlanForLanguage(route, evidence, normLang)
	if err := validateConsultativePlan(plan); err != nil {
		return false
	}
	recommendation := buildRunbookRecommendationForLanguage(route, plan, normLang)
	if err := validateRunbookRecommendation(recommendation); err != nil {
		return false
	}
	sendSSE(w, "plan", plan)
	sendSSE(w, "runbook", recommendation)
	return true
}

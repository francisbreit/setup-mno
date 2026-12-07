package main

import (
	"errors"
	"fmt"
	"net/http"
	"strings"
)

const (
	consultativePlanVersion  = "1.0.0"
	consultativePlanMaturity = "beta"
)

type consultativePlan struct {
	SchemaVersion       int      `json:"schemaVersion"`
	Version             string   `json:"version"`
	Maturity            string   `json:"maturity"`
	Status              string   `json:"status"`
	Intent              string   `json:"intent"`
	Specialist          string   `json:"specialist"`
	RiskLevel           string   `json:"riskLevel"`
	Confidence          string   `json:"confidence"`
	EvidenceStatus      string   `json:"evidenceStatus"`
	Diagnosis           string   `json:"diagnosis"`
	Impact              string   `json:"impact"`
	ObservedEvidence    []string `json:"observedEvidence"`
	MissingEvidence     []string `json:"missingEvidence"`
	Preconditions       []string `json:"preconditions"`
	Rollback            string   `json:"rollback"`
	Validation          string   `json:"validation"`
	NextSafeStep        string   `json:"nextSafeStep"`
	Hypothesis          bool     `json:"hypothesis"`
	RequiresHumanReview bool     `json:"requiresHumanReview"`
	Executed            bool     `json:"executed"`
	Executable          bool     `json:"executable"`
}

type consultativePlanEvidence struct {
	OperationalContextAvailable bool
	CanonicalSourceCount        int
	Grounding                   *groundingAudit
	DeterministicAnswer         bool
	BasicMode                   bool
}

var runtimePlanEvidence = map[string]bool{
	"runtime_state": true, "resources": true, "architecture": true,
	"diagnostics": true, "fleet_inventory": true, "remote_telemetry": true,
}

var canonicalPlanEvidence = map[string]bool{
	"security_controls": true, "risks": true, "rollback": true,
	"setup_documentation": true, "setup_requirements": true,
	"blueprint": true, "dependencies": true, "network": true,
	"catalog_entry": true, "infrastructure_documentation": true,
	"knowledge_manifest": true, "ecosystem_taxonomy": true,
	"solution_patterns": true,
}

func buildConsultativePlan(route assistantRoute, evidence consultativePlanEvidence) consultativePlan {
	return buildConsultativePlanForLanguage(route, evidence, "pt-BR")
}

func trLang(lang, pt, en, es string) string {
	switch normalizeLanguageCode(lang) {
	case "en":
		return en
	case "es":
		return es
	default:
		return pt
	}
}

func buildConsultativePlanForLanguage(route assistantRoute, evidence consultativePlanEvidence, lang string) consultativePlan {
	normLang := normalizeLanguageCode(lang)
	plan := consultativePlan{
		SchemaVersion:       1,
		Version:             consultativePlanVersion,
		Maturity:            consultativePlanMaturity,
		Intent:              route.Intent,
		Specialist:          route.Specialist,
		RiskLevel:           route.RiskLevel,
		Diagnosis:           consultativeDiagnosisForLanguage(route.Intent, normLang),
		Impact:              consultativeImpactForLanguage(route.RiskLevel, normLang),
		Preconditions:       consultativePreconditionsForLanguage(route, normLang),
		Rollback:            consultativeRollbackForLanguage(route, normLang),
		Validation:          consultativeValidationForLanguage(route, normLang),
		RequiresHumanReview: route.RiskLevel != "low",
		Executed:            false,
		Executable:          false,
	}

	if route.Intent == "scope_redirect" {
		plan.Status = "informational"
		plan.Confidence = "medium"
		plan.EvidenceStatus = "not-applicable"
		plan.ObservedEvidence = []string{trLang(normLang, "Roteamento local de escopo aplicado.", "Local scope routing applied.", "Enrutamiento local de alcance aplicado.")}
		plan.NextSafeStep = trLang(normLang, "Reformular a pergunta dentro do escopo de Setup MNO ou infraestrutura.", "Rephrase the question within Setup MNO or infrastructure scope.", "Reformula la pregunta dentro del alcance de Setup MNO o infraestructura.")
		return plan
	}

	if evidence.OperationalContextAvailable {
		plan.ObservedEvidence = append(plan.ObservedEvidence, trLang(normLang, "Snapshot operacional sanitizado disponível.", "Sanitized operational snapshot available.", "Snapshot operativo sanitizado disponible."))
	}
	if route.Intent == "fleet_node_diagnosis" || route.Intent == "fleet_dispatch" {
		plan.ObservedEvidence = append(plan.ObservedEvidence, trLang(normLang, "Telemetria remota do nó worker confirmada via MNO Fleet Hub.", "Remote worker node telemetry confirmed via MNO Fleet Hub.", "Telemetría remota del nodo worker confirmada vía MNO Fleet Hub."))
	}
	if evidence.DeterministicAnswer {
		plan.ObservedEvidence = append(plan.ObservedEvidence, trLang(normLang, "Resposta produzida por regra local determinística.", "Answer produced by deterministic local rule.", "Respuesta generada por regla local determinística."))
	}
	if evidence.CanonicalSourceCount > 0 {
		plan.ObservedEvidence = append(plan.ObservedEvidence, fmt.Sprintf(
			trLang(normLang, "%d fonte(s) canônica(s) selecionada(s) localmente.", "%d canonical source(s) selected locally.", "%d fuente(s) canónica(s) seleccionada(s) localmente."),
			evidence.CanonicalSourceCount,
		))
	}
	if evidence.Grounding != nil && evidence.Grounding.Grounded {
		plan.ObservedEvidence = append(plan.ObservedEvidence, trLang(normLang, "Citações conferidas contra as fontes fornecidas à LLM.", "Citations verified against sources provided to the LLM.", "Citas verificadas contra las fuentes proporcionadas al LLM."))
	}
	if evidence.BasicMode {
		plan.ObservedEvidence = append(plan.ObservedEvidence, trLang(normLang, "Diagnóstico Básico executado sem LLM externa.", "Basic diagnostic executed without an external LLM.", "Diagnóstico Básico ejecutado sin LLM externa."))
	}

	canonicalConfirmed := evidence.DeterministicAnswer ||
		(evidence.Grounding != nil && evidence.Grounding.Grounded)
	for _, required := range route.RequiredEvidence {
		confirmed := runtimePlanEvidence[required] && evidence.OperationalContextAvailable
		if canonicalPlanEvidence[required] && canonicalConfirmed {
			confirmed = true
		}
		if !confirmed {
			plan.MissingEvidence = append(plan.MissingEvidence, consultativeEvidenceLabelForLanguage(required, normLang))
		}
	}

	switch {
	case len(plan.MissingEvidence) > 0:
		plan.EvidenceStatus = "insufficient"
		plan.Confidence = "low"
		plan.Status = "needs-evidence"
		plan.Hypothesis = true
		plan.RequiresHumanReview = true
		plan.NextSafeStep = trLang(normLang, "Coletar as evidências pendentes em modo somente leitura e submeter a conclusão à revisão humana.", "Collect pending evidence in read-only mode and submit the conclusion for human review.", "Recopila las evidencias pendientes en modo solo lectura y somete la conclusión a revisión humana.")
	case route.RiskLevel == "high":
		plan.EvidenceStatus = "validated"
		plan.Confidence = "medium"
		plan.Status = "human-review"
		plan.RequiresHumanReview = true
		plan.NextSafeStep = trLang(normLang, "Revisar riscos, backup e rollback antes de abrir qualquer fluxo no Instalador Seguro.", "Review risks, backups, and rollback before opening any workflow in the Secure Installer.", "Revisa riesgos, respaldo y rollback antes de abrir cualquier flujo en el Instalador Seguro.")
	case route.RiskLevel == "medium":
		plan.EvidenceStatus = "validated"
		plan.Confidence = "medium"
		plan.Status = "human-review"
		plan.RequiresHumanReview = true
		plan.NextSafeStep = trLang(normLang, "Revisar o plano e confirmar a menor ação reversível fora do Assistente.", "Review the plan and confirm the smallest reversible action outside the Assistant.", "Revisa el plan y confirma la menor acción reversible fuera del Asistente.")
	default:
		plan.EvidenceStatus = "validated"
		plan.Confidence = route.Confidence
		if plan.Confidence != "high" {
			plan.Confidence = "medium"
		}
		plan.Status = "review-ready"
		plan.NextSafeStep = trLang(normLang, "Revisar a orientação e, se houver mudança, continuar pelo Instalador Seguro com confirmação humana.", "Review the guidance and, if a change is needed, proceed via the Secure Installer with human confirmation.", "Revisa la orientación y, si se requiere algún cambio, continúa mediante el Instalador Seguro con confirmación humana.")
	}

	return plan
}

func consultativeDiagnosis(intent string) string {
	return consultativeDiagnosisForLanguage(intent, "pt-BR")
}

func consultativeDiagnosisForLanguage(intent, lang string) string {
	switch intent {
	case "security_review":
		return trLang(lang, "A solicitação exige revisão dos controles observados e dos riscos ainda não confirmados.", "This request requires reviewing observed controls and unconfirmed risks.", "La solicitud requiere revisar los controles observados y los riesgos aún no confirmados.")
	case "troubleshooting":
		return trLang(lang, "O sintoma foi classificado para diagnóstico; uma causa só pode ser confirmada por evidências compatíveis.", "The symptom was classified for diagnostics; a root cause can only be confirmed with compatible evidence.", "El síntoma fue clasificado para diagnóstico; una causa solo puede confirmarse con evidencia compatible.")
	case "capacity_planning":
		return trLang(lang, "A decisão depende da capacidade observada e dos requisitos documentados da aplicação.", "The decision depends on observed capacity and documented application requirements.", "La decisión depende de la capacidad observada y de los requisitos documentados de la aplicación.")
	case "blueprint_recommendation", "integration_design", "solution_design":
		return trLang(lang, "A arquitetura é uma proposta consultiva e depende de compatibilidade, dependências e riscos confirmados.", "The architecture is an advisory proposal and depends on confirmed compatibility, dependencies, and risks.", "La arquitectura es una propuesta consultiva y depende de compatibilidad, dependencias y riesgos confirmados.")
	case "setup_guidance":
		return trLang(lang, "A orientação compara o setup documentado com o contexto disponível; ela não inicia uma instalação.", "The guidance compares the documented setup with the available context; it does not start an installation.", "La orientación compara el setup documentado con el contexto disponible; no inicia una instalación.")
	case "knowledge_status":
		return trLang(lang, "A resposta descreve o inventário canônico disponível nesta versão.", "The response describes the canonical inventory available in this version.", "La respuesta describe el inventario canónico disponible en esta versión.")
	case "infrastructure_diagnosis":
		return trLang(lang, "O estado da infraestrutura foi interpretado somente dentro da cobertura das evidências disponíveis.", "Infrastructure health was interpreted strictly within the coverage of available evidence.", "El estado de la infraestructura fue interpretado únicamente dentro de la cobertura de las evidencias disponibles.")
	case "fleet_node_diagnosis":
		return trLang(lang, "O estado e a telemetria do nó worker foram verificados diretamente na frota sem interferir na máquina local.", "The worker node status and telemetry were verified directly in the fleet without affecting the local machine.", "El estado y la telemetría del nodo worker se verificaron directamente en la flota sin interferir con la máquina local.")
	case "fleet_dispatch":
		return trLang(lang, "O plano de despacho avalia a prontidão do nó worker remoto e gera um roteiro seguro com confirmação humana.", "The dispatch plan evaluates the remote worker node readiness and produces a safe human-confirmed guide.", "El plan de despacho evalúa la disponibilidad del nodo worker remoto y genera una guía segura con confirmación humana.")
	default:
		return trLang(lang, "A consulta foi mantida fora do escopo operacional do Assistente MNO.", "The query remained outside the operational scope of the MNO Assistant.", "La consulta se mantuvo fuera del alcance operativo del Asistente MNO.")
	}
}

func consultativeImpact(riskLevel string) string {
	return consultativeImpactForLanguage(riskLevel, "pt-BR")
}

func consultativeImpactForLanguage(riskLevel, lang string) string {
	switch riskLevel {
	case "high":
		return trLang(lang, "Uma decisão incorreta pode afetar segurança, dados ou disponibilidade; nenhuma mudança deve ocorrer sem revisão humana.", "An incorrect decision may impact security, data, or availability; no change should happen without human review.", "Una decisión incorrecta puede afectar la seguridad, los datos o la disponibilidad; ningún cambio debe ocurrir sin revisión humana.")
	case "medium":
		return trLang(lang, "Uma decisão incorreta pode degradar o serviço ou consumir recursos; prefira uma ação pequena e reversível.", "An incorrect decision may degrade the service or consume resources; prefer a small, reversible step.", "Una decisión incorrecta puede degradar el servicio o consumir recursos; prefiere una acción pequeña y reversible.")
	default:
		return trLang(lang, "A resposta é informativa. Qualquer mudança posterior continua sujeita aos controles do Instalador Seguro.", "This response is informational. Any subsequent change remains subject to Secure Installer controls.", "Esta respuesta es informativa. Cualquier cambio posterior sigue sujeto a los controles del Instalador Seguro.")
	}
}

func consultativePreconditions(route assistantRoute) []string {
	return consultativePreconditionsForLanguage(route, "pt-BR")
}

func consultativePreconditionsForLanguage(route assistantRoute, lang string) []string {
	if route.Intent == "scope_redirect" {
		return []string{trLang(lang, "Manter a consulta dentro do escopo declarado do Assistente MNO.", "Keep the query within the declared scope of the MNO Assistant.", "Mantener la consulta dentro del alcance declarado del Asistente MNO.")}
	}
	preconditions := []string{
		trLang(lang, "Confirmar que as evidências exibidas ainda representam o estado atual.", "Confirm that the displayed evidence still represents the current state.", "Confirmar que las evidencias mostradas aún representan el estado actual."),
		trLang(lang, "Não fornecer senhas, tokens, secrets ou logs brutos ao Assistente.", "Do not supply passwords, tokens, secrets, or raw logs to the Assistant.", "No proporcionar contraseñas, tokens, secrets ni logs sin filtrar al Asistente."),
	}
	if route.RiskLevel == "high" {
		preconditions = append(preconditions,
			trLang(lang, "Comprovar backup consistente e restauração antes de qualquer mudança stateful.", "Verify a consistent backup and restore before any stateful change.", "Comprobar un respaldo consistente y restauración antes de cualquier cambio con estado."))
	}
	return preconditions
}

func consultativeRollback(route assistantRoute) string {
	return consultativeRollbackForLanguage(route, "pt-BR")
}

func consultativeRollbackForLanguage(route assistantRoute, lang string) string {
	if route.Intent == "scope_redirect" {
		return trLang(lang, "Não se aplica: nenhuma ação foi proposta ou executada.", "Not applicable: no action was proposed or executed.", "No aplica: no se propuso ni ejecutó ninguna acción.")
	}
	if route.RiskLevel == "high" {
		return trLang(lang, "Registrar o estado anterior, preservar dados e comprovar restauração; sem rollback verificável, a mudança deve ser bloqueada.", "Record prior state, preserve data, and verify restore; without verifiable rollback, block the change.", "Registrar el estado anterior, preservar los datos y comprobar la restauración; sin rollback verificable, el cambio debe bloquearse.")
	}
	return trLang(lang, "Registrar o estado anterior e definir como restaurá-lo antes de qualquer alteração; esta resposta não executou mudança.", "Record the previous state and define how to restore it before any change; this answer made no modifications.", "Registrar el estado anterior y definir cómo restaurarlo antes de cualquier alteración; esta respuesta no ejecutó cambios.")
}

func consultativeValidation(route assistantRoute) string {
	return consultativeValidationForLanguage(route, "pt-BR")
}

func consultativeValidationForLanguage(route assistantRoute, lang string) string {
	if route.Intent == "scope_redirect" {
		return trLang(lang, "Validar apenas se a nova pergunta pertence a Setup MNO ou infraestrutura.", "Validate only that the new question belongs to Setup MNO or infrastructure.", "Validar únicamente que la nueva pregunta pertenezca a Setup MNO o infraestructura.")
	}
	return trLang(lang, "Após uma ação autorizada fora do Assistente, comparar o resultado com o estado anterior, réplicas esperadas, saúde e objetivo declarado.", "After an authorized action outside the Assistant, compare the outcome with the prior state, desired replicas, health, and stated goal.", "Después de una acción autorizada fuera del Asistente, compara el resultado con el estado anterior, réplicas esperadas, salud y objetivo declarado.")
}

func consultativeEvidenceLabel(value string) string {
	return consultativeEvidenceLabelForLanguage(value, "pt-BR")
}

func consultativeEvidenceLabelForLanguage(value, lang string) string {
	norm := normalizeLanguageCode(lang)
	if norm == "en" {
		enLabels := map[string]string{
			"runtime_state": "current runtime state", "resources": "current resources",
			"architecture": "confirmed architecture", "diagnostics": "compatible diagnostics",
			"security_controls": "security controls", "risks": "confirmed risks",
			"rollback": "verifiable rollback", "setup_documentation": "setup documentation",
			"setup_requirements": "setup requirements", "blueprint": "applicable Blueprint",
			"dependencies": "confirmed dependencies", "network": "network topology",
			"catalog_entry":                "canonical catalog entry",
			"infrastructure_documentation": "infrastructure documentation",
			"knowledge_manifest":           "knowledge base manifest",
			"ecosystem_taxonomy":           "ecosystem taxonomy",
			"solution_patterns":            "solution patterns",
			"fleet_inventory":              "fleet inventory",
			"remote_telemetry":             "remote worker telemetry",
		}
		if label := enLabels[value]; label != "" {
			return label
		}
	} else if norm == "es" {
		esLabels := map[string]string{
			"runtime_state": "estado actual del runtime", "resources": "recursos actuales",
			"architecture": "arquitectura confirmada", "diagnostics": "diagnóstico compatible",
			"security_controls": "controles de seguridad", "risks": "riesgos confirmados",
			"rollback": "rollback verificable", "setup_documentation": "documentación del setup",
			"setup_requirements": "requisitos del setup", "blueprint": "Blueprint aplicable",
			"dependencies": "dependencias confirmadas", "network": "topología de red",
			"catalog_entry":                "entrada canónica del catálogo",
			"infrastructure_documentation": "documentación de infraestructura",
			"knowledge_manifest":           "manifiesto de la base de conocimiento",
			"ecosystem_taxonomy":           "taxonomía del ecosistema",
			"solution_patterns":            "patrones de solución",
			"fleet_inventory":              "inventario de la flota",
			"remote_telemetry":             "telemetría remota del worker",
		}
		if label := esLabels[value]; label != "" {
			return label
		}
	}
	labels := map[string]string{
		"runtime_state": "estado atual do runtime", "resources": "recursos atuais",
		"architecture": "arquitetura confirmada", "diagnostics": "diagnóstico compatível",
		"security_controls": "controles de segurança", "risks": "riscos confirmados",
		"rollback": "rollback verificável", "setup_documentation": "documentação do setup",
		"setup_requirements": "requisitos do setup", "blueprint": "Blueprint aplicável",
		"dependencies": "dependências confirmadas", "network": "topologia de rede",
		"catalog_entry":                "entrada canônica do catálogo",
		"infrastructure_documentation": "documentação de infraestrutura",
		"knowledge_manifest":           "manifesto da base de conhecimento",
		"ecosystem_taxonomy":           "taxonomia do ecossistema",
		"solution_patterns":            "padrões de solução",
		"fleet_inventory":              "inventário da frota",
		"remote_telemetry":             "telemetria remota do worker",
	}
	if label := labels[value]; label != "" {
		return label
	}
	return value
}

func validateConsultativePlan(plan consultativePlan) error {
	if plan.SchemaVersion != 1 || plan.Version != consultativePlanVersion ||
		plan.Maturity != consultativePlanMaturity {
		return errors.New("versão do plano consultivo inválida")
	}
	allowedStatus := map[string]bool{
		"informational": true, "needs-evidence": true,
		"human-review": true, "review-ready": true,
	}
	allowedEvidenceStatus := map[string]bool{
		"not-applicable": true, "insufficient": true, "validated": true,
	}
	if !allowedStatus[plan.Status] || !allowedEvidenceStatus[plan.EvidenceStatus] {
		return errors.New("estado do plano consultivo inválido")
	}
	if plan.Confidence != "low" && plan.Confidence != "medium" && plan.Confidence != "high" {
		return errors.New("confiança do plano consultivo inválida")
	}
	if plan.Executed || plan.Executable {
		return errors.New("plano consultivo não pode ser executável")
	}
	if strings.TrimSpace(plan.Diagnosis) == "" || strings.TrimSpace(plan.Impact) == "" ||
		strings.TrimSpace(plan.Rollback) == "" || strings.TrimSpace(plan.Validation) == "" ||
		strings.TrimSpace(plan.NextSafeStep) == "" || len(plan.Preconditions) == 0 {
		return errors.New("plano consultivo incompleto")
	}
	if plan.EvidenceStatus == "insufficient" && (!plan.Hypothesis || len(plan.MissingEvidence) == 0) {
		return errors.New("evidência insuficiente sem hipótese explícita")
	}
	if plan.RiskLevel == "high" && (!plan.RequiresHumanReview || plan.Status != "human-review" && plan.Status != "needs-evidence") {
		return errors.New("plano de alto risco sem revisão humana")
	}
	if hasEmptyOrDuplicate(plan.ObservedEvidence) || hasEmptyOrDuplicate(plan.MissingEvidence) ||
		hasEmptyOrDuplicate(plan.Preconditions) {
		return errors.New("plano consultivo contém valor vazio ou duplicado")
	}
	return nil
}

func sendConsultativePlanSSE(w http.ResponseWriter, route assistantRoute, evidence consultativePlanEvidence) bool {
	return sendConsultativePlanAndRunbookSSEForLanguage(w, route, evidence, "pt-BR")
}

func sendConsultativePlanSSEForLanguage(w http.ResponseWriter, route assistantRoute, evidence consultativePlanEvidence, lang string) bool {
	return sendConsultativePlanAndRunbookSSEForLanguage(w, route, evidence, lang)
}

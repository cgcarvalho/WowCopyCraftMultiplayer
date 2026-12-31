extends RefCounted
## Immutable cached skill variants include the selected talent's actual numbers.
static func resolve(build: Dictionary,id: String,skill: Dictionary) -> Dictionary:
	match id:
		"raider_cut":
			if TalentTree3D.has(build,"raider_wounds"):skill.description+=" Feridas causam 25% mais dano."
			if TalentTree3D.has(build,"raider_valor"):skill.description+=" Com três Feridas, gera mais 6 Valor; intervalo de 4 s."
		"raider_axe":
			if TalentTree3D.has(build,"raider_return"):skill.description="16 na ida e 15 na volta. Ambos os contatos aplicam uma Ferida, até três. Gera 8 Valor na ida."
		"jarl_strike":
			skill.power=20 if TalentTree3D.has(build,"jarl_threat") else 14
			skill.description="%d de dano, 10 Valor e %d de escudo pessoal por 6 s; reaplicar renova." % [skill.power,12 if TalentTree3D.has(build,"jarl_carving") else 8]
			if TalentTree3D.has(build,"jarl_threat"):skill.description+=" Gera 40% mais ameaça."
		"jarl_wall":
			if TalentTree3D.has(build,"jarl_stride"):skill.description=skill.description.replace("Anda a 70% da velocidade","Anda à velocidade normal")
			if TalentTree3D.has(build,"jarl_perfect"):skill.description+=" Bloquear nos primeiros 0,4 s prepara um contra-ataque de 18; uma preparação por uso."
		"virt_note":skill.description+=" Chance de crítico: %d%%; dano crítico dobrado." % (30 if TalentTree3D.has(build,"virt_note_power") else 15)
		"virt_chord":
			if TalentTree3D.has(build,"virt_echo_power"):skill.description=skill.description.replace("Eco de 8","Eco de 12")
		"virt_crescendo":
			if TalentTree3D.has(build,"virt_instant"):skill.description+=" Com três Harmonias, fica instantâneo."
			if TalentTree3D.has(build,"virt_counterpoint"):skill.description+=" Contra sua marca de Acorde, reduz a recarga do Acorde em 3 s, uma vez."
		"virt_encore":
			if TalentTree3D.has(build,"virt_grand_encore"):skill.description=skill.description.replace("75%","100%")
		"maestro_mend":
			skill.power=26 if TalentTree3D.has(build,"maestro_mend_power") else 22
			skill.description="Cura %d PV. Gera Harmonia apenas na alternância e com cura efetiva." % skill.power
			if TalentTree3D.has(build,"maestro_instant"):skill.description+=" Com três Harmonias, consome uma para ficar instantâneo."
		"maestro_guard":
			skill.power=23 if TalentTree3D.has(build,"maestro_guard_power") else 18
			skill.duration=8 if TalentTree3D.has(build,"maestro_guard_power") else 6
			skill.description="%d de escudo por %d s. Reaplicar substitui o próprio restante; só a primeira absorção pode conceder Harmonia por alternância." % [skill.power,skill.duration]
		"maestro_refrain":
			if TalentTree3D.has(build,"maestro_mobile"):skill.description+=" Pode conjurar em movimento a 75% da velocidade; a zona continua fixa."
		"maestro_hope":
			if TalentTree3D.has(build,"maestro_cleanse"):skill.description+=" A cura inicial aumenta 25% e remove um DoT hostil elegível por aliado; mantém marcas de mecânica."
	return skill

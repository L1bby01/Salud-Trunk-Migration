--Titanium Authorised Sql140
IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource7Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource7Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE tPatientClinicalNoteText
	FROM dbo.PatientClinicalNoteText AS tPatientClinicalNoteText
	INNER JOIN dbo.PatientClinicalNote AS tPatientClinicalNote ON tPatientClinicalNote.[PatientClinicalNoteTextId] = tPatientClinicalNoteText.[Id]
	WHERE tPatientClinicalNote.[MigrationSource7Id] IS NOT NULL
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource7Id] IS NOT NULL
GO

DECLARE @ColumnDescriptions TABLE ([ColumnHeader] NVARCHAR(200), [ColumnDescription] NVARCHAR(200), [FrenchColumnDescription] NVARCHAR(400),
QUESTION_CODE varchar(10))

INSERT INTO @ColumnDescriptions
	VALUES
		('INI_PRESENTING_COMPLAINT', 'Initial presenting complaint', 'Motif d''admission',null),
		('INI_DENTAL_H_TRAUMA', 'Dental health trauma', 'Traumatisme dentaire',null),
		('INI_DENTAL_H_PREV_EXTRACTS', 'Dental health previous extractions', 'Santé dentaire Extractions antérieures',null),
		('INI_DENTAL_H_HABITS', 'Dental health habits', 'Habitudes en matière de santé dentaire',null),
		('INI_DENTAL_H_Notes', 'Dental health notes', 'Notes sur la santé dentaire',null),
--		('EXTRAO_SKELETAL_VERTICAL', 'Extraoral skeletal vertical', 'Squelette vertical extra-oral'),
--		('EXTRAO_SKELETAL_SAGITTAL', 'Extraoral skeletal sagittal', 'Squelette extra-oral sagittal'),
--		('EXTRAO_SKELETAL_TRANSVERSE', 'Extraoral skeletal transverse', 'Squelette transversal extra-oral'),
--		('EXTRAO_ST_LIP_COMP', 'Extraoral Soft tissue lip competence', 'Compétence des tissus mous extra-oraux des lèvres'),
--		('EXTRAO_ST_NASO_LABIAL_ANGLE', 'Extraoral nasolabial angle', 'Angle naso-labial extra-oral'),
--		('EXTRAO_TMJ_JOINT_PAIN', 'Extraoral TMJ joint pain', 'Douleurs extra-orales de l''articulation temporo-mandibulaire'),
--		('EXTRAO_TMJ_CLICKING','Extraoral TMJ joint clicking', 'Claquement extra-oral de l''articulation temporo-mandibulaire'),
--		('EXTRAO_TMJ_DEVIATION_CLOSURE','Extraoral TMJ deviation closure', 'Fermeture de déviation de l''articulation temporo-mandibulaire extra-orale'),
		('EXTRAO_NOTES','Extraoral notes', 'Notes extra-orales',null),
--		('INTRAO_ORAL_HYGIENE','Intraoral hygiene', 'Hygiène intra-orale'),
		('INTRAO_LOWER_ARCH_LENGHT_D','Intraoral lower arch length D', 'Longueur de l''arcade inférieure intra-orale D', 'ARCHLN'),
		('INTRAO_LOWER_ARCH_SEGMENT_I','Intraoral lower arch segment I', 'Segment I de l''arcade inférieure intra-orale','LABSEG'),
--		('INTRAO_UPPER_ARCH_LENGHT_D','Intraoral upper arch length D', 'Longueur de l''arcade supérieure intra-orale D'),
--		('INTRAO_UPPER_ARCH_SEGMENT_I','Intraoral upper arch segment I', 'Segment de l''arcade supérieure intra-oral I'),
--		('OCCLUSION_INCISOR_CLASIF','Occlusion incisor classification', 'Classification des incisives occlusales'),
--		('OCCLUSION_OVERJET','Occlusion overjet', 'Surplomb d''occlusion'),
--		('OCCLUSION_OVERBITE','Occlusion overbite', 'Occlusion surocclusion'),
--		('OCCLUSION_MOLAR_REL_RIGHT','Occlusion molar relationship right', 'Relation molaire d''occlusion droite'),
--		('OCCLUSION_MOLAR_REL_LEFT','Occlusion molar relationship left', 'Relation molaire d''occlusion gauche'),
		('OCCLUSION_ANTERIOR_CROSSBITE','Occlusion anterior crossbite', 'Occlusion antérieure avec occlusion croisée','ANTCRB'),
--		('OCCLUSION_POST_BUC_CROSSBITE','Occlusion posterior buccal crossbite', 'Occlusion buccale postérieure croisée'),
--		('OCCLUSION_POST_LIN_CROSSBITE','Occlusion posterior lingual crossbite', 'Occlusion postérieure linguale croisée'),
		('OCCLUSION_UPPER_CENTRELINE','Occlusion upper centreline', 'Occlusion de la ligne médiane supérieure',null),
		('OCCLUSION_LOWER_CENTRELINE','Occlusion lower centreline', 'Occlusion de la ligne centrale inférieure',null),
		('OCCLUSION_COINCIDENT','Occlusion coincident', 'Occlusion coïncidente',null),
		('OCCLUSION_NOTES','Occlusion notes', 'Remarques sur les occultations',null),
		('IOTN_DHC','IOTN Dental health component', 'Composante santé dentaire de l''IOTN',null),
		('IOTN_AC','IOTN Aesthetic component', 'Composant esthétique IOTN',null), 
		('CEPH_SNA','Cephalometric SNA angle', 'Angle SNA céphalométrique',null), 
		('CEPH_SNB','Cephalometric SNB angle', 'Angle SNB céphalométrique',null), 
		('CEPH_ANB','Cephalometric ANB angle', 'Angle ANB céphalométrique',null), 
		('CEPH_WITS','Cephalometric WITS appraisal', 'Évaluation céphalométrique WITS',null), 
		('CEPH_MMA','Cephalometric Max/Mand plane angle', 'Angle céphalométrique du plan maxillaire/mandibulai',null), 
		('CEPH_UPPER_FACIAL_HEIGHT','Cephalometric upper facial height', 'Hauteur faciale supérieure céphalométrique',null), 
		('CEPH_LOWER_FACIAL_HEIGHT','Cephalometric lower facial height', 'Hauteur faciale inférieure céphalométrique',null), 
		('CEPH_FACIAL_PROPORTIONS','Cephalometric facial proportions', 'Proportions faciales céphalométriques',null), 
		('CEPH_UPPERI_TO_MAX_PLANE','Ceph upper incisor to maxillary plane', 'Incisive supérieure céphalique par rapport au plan maxillaire',null), 
		('CEPH_LOWERI_TO_MAN_PLANE','Ceph lower incisor to mandibular plane', 'Incisive inférieure céphalique par rapport au plan maxillaire',null), 
		('CEPH_INTERINCISAL_ANGLE','Ceph inter incisal angle', 'Angle inter-incisif céphalique',null), 
		('CEPH_LOWERI_TO_APOG','Ceph lower inc to APOG', 'Ceph Lower Inc à APOG',null), 
		('COMMENTS_DIAGNOSIS','Diagnosis comments', 'Commentaires sur le diagnostic',null), 
		('COMMENTS_AIMS_OF_TX','Aims of treatment comments', 'Objectifs du traitement Commentaires',null), 
		('COMMENTS_TREATMENT_PLAN','Treatment plan comments', 'Commentaires sur le plan de traitement',null),
		('TX_FIXED_APPLIANCES','Fixed appliances', 'Appareils fixes',null),
		('TX_FUNCTIONAL_APPLIANCE','Functional appliances', 'Appareils fonctionnels',null),
		('TX_REMOVABLE_APPLIANCE','Removable appliances', 'Appareils amovibles',null),
		('DHC_VALUE','IOTN Dental health component', 'Composante santé dentaire de l''IOTN',null), 
		('AC_VALUE','Aesthetic component value', 'Valeur de la composante esthétique',null),
--		('CENTRELINE_UPPER_VALUE','Centreline upper value', 'Valeur supérieure de la ligne médiane'), 
--		('CENTRELINE_LOWER_VALUE','Centreline lower value', 'Valeur inférieure de la ligne médiane'), 
--		('EXTRAO_ST_LIP_LINE','Extraoral soft tissue lip line', 'Ligne des lèvres des tissus mous extra-oraux'), 
		('PRESENTING_COMPLAINT','Presenting complaint', 'Présentation de la plainte',null), 
--		('INTRAO_CARIES_RATE','Intraoral caries rate', 'Taux de caries intra-orales'), 
		('OCCLUSION_CANINE_REL','Canine relationship', 'Rapport de canine','CANREL'), 
		('MX_SPACE_REQ_RIGHT','Maxillary space required right', 'Espace maxillaire requis à droite',null), 
		('MD_SPACE_AV_RIGHT','Mandibular space available right', 'Espace mandibulaire disponible à droite',null), 
		('MD_SPACE_AV_LEFT','Mandibular space available left', 'Espace mandibulaire disponible à gauche',null), 
		('MX_SPACE_REQ_LEFT','Maxillary space required left', 'Espace maxillaire requis à gauche',null), 
		('MD_SPACE_REQ_RIGHT','Mandibular space required right', 'Espace mandibulaire requis à droite',null),
		('MD_SPACE_REQ_LEFT','Mandibular space required left', 'Espace mandibulaire requis à gauche',null), 
		('MD_CROW_AN','Mandibular crowding anterior', 'Encombrement mandibulaire antérieur',null),
		('MX_CROW_AN','Maxillary crowding anterior', 'Encombrement maxillaire antérieur',null), 
		('MX_SPACE_AV_RIGHT','Maxillary space available right', 'Espace maxillaire disponible à droite',null), 
		('MX_SPACE_AV_LEFT','Maxillary space available left', 'Espace maxillaire disponible à gauche',null), 
--		('CENTRELINE_UPPERL_VALUE','Centreline upper left value', 'Valeur supérieure gauche de la ligne centrale'), 
--		('CENTRELINE_LOWERL_VALUE','Centreline lower left value', 'Valeur inférieure gauche de la ligne centrale'), 
		('OCCLUSAL_ANALYSIS','Occlusal analysis', 'Analyse occlusale','OCCANLSYS'), 
		('AIMS_OF_TX','Aims of treatment', 'Objectifs du traitement',null),
		('NOTI_DHC','IOTN Dental health component', 'Composante santé dentaire de l''IOTN',null), 
		('NOTI_AC','IOTN Aesthetic component', 'Composant esthétique IOTN',null), 
		('NOTI_DHC_VALUE','IOTN Dental health component value', 'Valeur de la composante santé dentaire de l''IOTN',null), 
		('NOTI_AC_VALUE','IOTN Aesthetic component value', 'Valeur des composants esthétiques IOTN',null), 
--		('OVERJET','Overjet', 'Vérifié'),
--		('OVERBITE','Overbite', 'Surocclusion'),
--		('CANRR','Canine relationship right', 'Droit des relations canines'),
--		('CANRL','Canine relationship feft', 'Relation canine laissée'),
--		('MOLARRL','Molar relationship left', 'Relation molaire gauche'),
--		('MOLARRR','Molar relationship right', 'Relation molaire droite'),
		('MX_SPACE_AV_AN','Maxillary space available anterior', 'Espace maxillaire disponible antérieur',null),
		('MX_SPACE_REQ_AN','Maxillary space required anterior', 'Espace maxillaire requis antérieur',null),
		('MX_CROW_LEFT','Maxillary crowding left', 'Encombrement maxillaire gauche',null),
		('MX_CROW_RIGHT','Maxillary crowding right', 'Encombrement maxillaire droit',null),
		('MD_SPACE_AV_AN','Mandibular space available anterior', 'Espace mandibulaire disponible antérieur',null),
		('MD_SPACE_REQ_AN','Mandibular space required anterior', 'Espace mandibulaire requis antérieur',null),
		('MD_CROW_LEFT','Mandibular crowding left', 'Encombrement mandibulaire gauche',null),
		('MD_CROW_RIGHT','Mandibular crowding right', 'Encombrement mandibulaire droit',null)


SELECT [ORTHO_CHART_RECORDING_ID], [CHART_REF], [REC_DATE], [EPISODE_REF], [Colname], [ColContents], NEWID() AS 'PatientClinicalNoteTextId'
	INTO #OrthoColumns 
	FROM dbo.DHS_ORTHO_CHART_RECORDING AS sOrthoChartRecordig
	CROSS APPLY (VALUES 
		('INI_PRESENTING_COMPLAINT', INI_PRESENTING_COMPLAINT),
		('INI_DENTAL_H_TRAUMA', INI_DENTAL_H_TRAUMA),
		('INI_DENTAL_H_PREV_EXTRACTS', INI_DENTAL_H_PREV_EXTRACTS),
		('INI_DENTAL_H_HABITS', INI_DENTAL_H_HABITS),
		('INI_DENTAL_H_Notes', INI_DENTAL_H_Notes),
		('EXTRAO_SKELETAL_VERTICAL', EXTRAO_SKELETAL_VERTICAL),
		('EXTRAO_SKELETAL_SAGITTAL', EXTRAO_SKELETAL_SAGITTAL),
		('EXTRAO_SKELETAL_TRANSVERSE', EXTRAO_SKELETAL_TRANSVERSE),
		('EXTRAO_ST_LIP_COMP', EXTRAO_ST_LIP_COMP),
		('EXTRAO_ST_NASO_LABIAL_ANGLE', EXTRAO_ST_NASO_LABIAL_ANGLE),
		('EXTRAO_TMJ_JOINT_PAIN', EXTRAO_TMJ_JOINT_PAIN),
		('EXTRAO_TMJ_CLICKING', EXTRAO_TMJ_CLICKING),
		('EXTRAO_TMJ_DEVIATION_CLOSURE', EXTRAO_TMJ_DEVIATION_CLOSURE),
		('EXTRAO_NOTES', EXTRAO_NOTES),
		('INTRAO_ORAL_HYGIENE', INTRAO_ORAL_HYGIENE),
		('INTRAO_LOWER_ARCH_LENGHT_D', INTRAO_LOWER_ARCH_LENGHT_D),
		('INTRAO_LOWER_ARCH_SEGMENT_I', INTRAO_LOWER_ARCH_SEGMENT_I),
		('INTRAO_UPPER_ARCH_LENGHT_D', INTRAO_UPPER_ARCH_LENGHT_D),
		('INTRAO_UPPER_ARCH_SEGMENT_I', INTRAO_UPPER_ARCH_SEGMENT_I),
		('OCCLUSION_INCISOR_CLASIF', OCCLUSION_INCISOR_CLASIF),
		('OCCLUSION_OVERJET', OCCLUSION_OVERJET),
		('OCCLUSION_OVERBITE', OCCLUSION_OVERBITE),
		('OCCLUSION_MOLAR_REL_RIGHT', OCCLUSION_MOLAR_REL_RIGHT),
		('OCCLUSION_MOLAR_REL_LEFT', OCCLUSION_MOLAR_REL_LEFT),
		('OCCLUSION_ANTERIOR_CROSSBITE', OCCLUSION_ANTERIOR_CROSSBITE),
		('OCCLUSION_POST_BUC_CROSSBITE', OCCLUSION_POST_BUC_CROSSBITE),
		('OCCLUSION_POST_LIN_CROSSBITE', OCCLUSION_POST_LIN_CROSSBITE),
		('OCCLUSION_UPPER_CENTRELINE', OCCLUSION_UPPER_CENTRELINE),
		('OCCLUSION_LOWER_CENTRELINE', OCCLUSION_LOWER_CENTRELINE),
		('OCCLUSION_COINCIDENT', OCCLUSION_COINCIDENT),
		('OCCLUSION_NOTES', OCCLUSION_NOTES),
		('IOTN_DHC', IOTN_DHC),
		('IOTN_AC', IOTN_AC),
		('CEPH_SNA', CEPH_SNA),
		('CEPH_SNB', CEPH_SNB),
		('CEPH_ANB', CEPH_ANB),
		('CEPH_WITS', CEPH_WITS),
		('CEPH_MMA', CEPH_MMA),
		('CEPH_UPPER_FACIAL_HEIGHT', CEPH_UPPER_FACIAL_HEIGHT),
		('CEPH_LOWER_FACIAL_HEIGHT', CEPH_LOWER_FACIAL_HEIGHT),
		('CEPH_FACIAL_PROPORTIONS', CEPH_FACIAL_PROPORTIONS),
		('CEPH_UPPERI_TO_MAX_PLANE', CEPH_UPPERI_TO_MAX_PLANE),
		('CEPH_LOWERI_TO_MAN_PLANE', CEPH_LOWERI_TO_MAN_PLANE),
		('CEPH_INTERINCISAL_ANGLE', CEPH_INTERINCISAL_ANGLE),
		('CEPH_LOWERI_TO_APOG', CEPH_LOWERI_TO_APOG),
		('COMMENTS_DIAGNOSIS', COMMENTS_DIAGNOSIS),
		('COMMENTS_AIMS_OF_TX', COMMENTS_AIMS_OF_TX),
		('COMMENTS_TREATMENT_PLAN', COMMENTS_TREATMENT_PLAN),
		('TX_FIXED_APPLIANCES', TX_FIXED_APPLIANCES),
		('TX_FUNCTIONAL_APPLIANCE', TX_FUNCTIONAL_APPLIANCE),
		('TX_REMOVABLE_APPLIANCE', TX_REMOVABLE_APPLIANCE),
		('DHC_VALUE', DHC_VALUE),
		('AC_VALUE', AC_VALUE),
		('CENTRELINE_UPPER_VALUE', CAST(CENTRELINE_UPPER_VALUE AS VARCHAR(10))),
		('CENTRELINE_LOWER_VALUE', cast (CENTRELINE_LOWER_VALUE AS VARCHAR(10))),
		('EXTRAO_ST_LIP_LINE', EXTRAO_ST_LIP_LINE),
		('PRESENTING_COMPLAINT', PRESENTING_COMPLAINT),
		('INTRAO_CARIES_RATE', INTRAO_CARIES_RATE),
		('OCCLUSION_CANINE_REL', OCCLUSION_CANINE_REL),
		('MX_SPACE_REQ_RIGHT', CAST(MX_SPACE_REQ_RIGHT AS VARCHAR(10))),
		('MD_SPACE_AV_RIGHT', CAST(MD_SPACE_AV_RIGHT AS VARCHAR(10))),
		('MD_SPACE_AV_LEFT', CAST(MD_SPACE_AV_LEFT AS VARCHAR(10))),
		('MD_SPACE_REQ_LEFT', CAST(MD_SPACE_REQ_LEFT AS VARCHAR(10))),
		('MX_SPACE_REQ_LEFT', CAST(MX_SPACE_REQ_LEFT AS VARCHAR(10))),
		('MD_SPACE_REQ_RIGHT', CAST(MD_SPACE_REQ_RIGHT AS VARCHAR(10))),
		('MD_CROW_AN', CAST(MD_CROW_AN AS VARCHAR(10))),
		('MX_CROW_AN', CAST(MX_CROW_AN AS VARCHAR(10))),
		('MX_SPACE_AV_RIGHT', CAST(MX_SPACE_AV_RIGHT AS VARCHAR(10))),
		('MX_SPACE_AV_LEFT', CAST(MX_SPACE_AV_LEFT AS VARCHAR(10))),
		('CENTRELINE_UPPERL_VALUE', CAST(CENTRELINE_UPPERL_VALUE AS VARCHAR(10))),
		('CENTRELINE_LOWERL_VALUE', CAST(CENTRELINE_LOWERL_VALUE AS VARCHAR(10))),
		('OCCLUSAL_ANALYSIS', OCCLUSAL_ANALYSIS),
		('AIMS_OF_TX', AIMS_OF_TX),
		('NOTI_DHC', NOTI_DHC),
		('NOTI_AC', NOTI_AC),
		('NOTI_DHC_VALUE', NOTI_DHC_VALUE),
		('NOTI_AC_VALUE', NOTI_AC_VALUE),
		('OVERJET', OVERJET),
		('OVERBITE', OVERBITE),
		('CANRR', CANRR),
		('CANRL', CANRL),
		('MOLARRL', MOLARRL),
		('MOLARRR', MOLARRR),
		('MX_SPACE_AV_AN', CAST(MX_SPACE_AV_AN AS VARCHAR(10))),
		('MX_SPACE_REQ_AN', CAST(MX_SPACE_REQ_AN AS VARCHAR(10))),
		('MX_CROW_LEFT', CAST(MX_CROW_LEFT AS VARCHAR(10))),
		('MX_CROW_RIGHT', CAST(MX_CROW_RIGHT AS VARCHAR(10))),
		('MD_SPACE_AV_AN', CAST(MD_SPACE_AV_AN AS VARCHAR(10))),
		('MD_SPACE_REQ_AN', CAST(MD_SPACE_REQ_AN AS VARCHAR(10))),
		('MD_CROW_LEFT', CAST(MD_CROW_LEFT AS VARCHAR(10))),
		('MD_CROW_RIGHT', CAST(MD_CROW_RIGHT AS VARCHAR(10)))
		) v ([Colname], [ColContents])
	WHERE NULLIF([ColContents], '') IS NOT NULL AND [ORTHO_CHART_RECORDING_ID] = 
		(SELECT MAX([ORTHO_CHART_RECORDING_ID]) FROM dbo.DHS_ORTHO_CHART_RECORDING WHERE [CHART_REF] = sOrthoChartRecordig.[CHART_REF])

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

/* string_agg version */
SELECT  [ORTHO_CHART_RECORDING_ID], [CHART_REF], [REC_DATE], [EPISODE_REF], N'<p><b>Tableau orthodontique de base</b></p><br>' + 
STRING_AGG( '<p>' + coalesce(dt.DESCRIPTION,cd.ColumnDescription) + ': ' + COALESCE(dtd.ANSWER_DESCRIPTION,ColContents) + '</p>','') 
		WITHIN GROUP (ORDER BY dt.TAB, dtd.ANSWER_ORDER) ClinicalText
into #StagedOrthoRecords
from #OrthoColumns oc
left join @ColumnDescriptions cd on cd.ColumnHeader = oc.Colname
left join DHS_DIAGNOSIS_TRANSFER dt on oc.Colname = dt.FIELD_NAME and FIELD_NAME <> 'DATABASE PROJECT' and FIELD_NAME is not null
left join DHS_DIAGNOSIS_TRANSFER_DETAILS dtd on ColContents = dtd.ANSWER_CODE and dtd.INTERNAL_QUESTION_CODE = coalesce(dt.INTERNAL_QUESTION_CODE, cd.QUESTION_CODE)
group by  [ORTHO_CHART_RECORDING_ID], [CHART_REF], [REC_DATE], [EPISODE_REF]

/* XML Path Version 
SELECT [ORTHO_CHART_RECORDING_ID], [CHART_REF], [REC_DATE], [EPISODE_REF],N'<p><b>Tableau orthodontique de base</b></p><br>'  + aq.ct as ClinicalText
into #StagedOrthoRecords
FROM
	(SELECT [ORTHO_CHART_RECORDING_ID], [CHART_REF], [REC_DATE], [EPISODE_REF], 
--		(SELECT 
			(SELECT 
				N'<p>' + cd.ColumnDescription + ': ' + ColContents + N'</p>'
				FROM #OrthoColumns  or2 
				JOIN @ColumnDescriptions cd on cd.ColumnHeader = or2.Colname
				where or2.CHART_REF =or1.CHART_REF and or2.EPISODE_REF = or1.EPISODE_REF and or2.REC_DATE = or1.REC_DATE
				FOR XML PATH, TYPE).value(N'.[1]', N'nvarchar(max)')  ct
	FROM #OrthoColumns  or1 
	group by or1.[ORTHO_CHART_RECORDING_ID], or1.CHART_REF, or1.EPISODE_REF, or1.REC_DATE) aq
*/

INSERT INTO dbo.PatientClinicalNote ([PatientId], [EpisodeId], [EncounterId], [Status], [PatientClinicalNoteTextId],
				[DateEntered], [ProviderId], [ClinicId], [Attached], [AuthStatus], [MigrationSource7Id])
SELECT
	e.PatientId, e.Id, encounter.EncounterId,  1 /* ePatientClinicalNoteStatus.Confirmed */, NEWID(), 
	Tzdb.ConvertZone(DATEADD(MILLISECOND, DATEDIFF(MILLISECOND, '1899-12-30', TIME_STAMP), DATE_STAMP), @timezone, @timezone, 1, 1),
	cs.STAFF_CODE, 'UDH', 0 /* eAttached.Patient */, 0 /* eAuthorisationStatus.NotRequired */, 
	sor.CHART_REF
FROM #StagedOrthoRecords sor
JOIN DHS_CHARTING_SUMMARY cs ON sor.CHART_REF = cs.CHART_REF
JOIN Episode e on sor.EPISODE_REF = LEFT(e.EpisodeNumber,10)
	OUTER APPLY (SELECT TOP 1 [Id] AS EncounterId
		FROM dbo.Encounter AS tEncounter
		WHERE tEncounter.[EpisodeId] = e.Id AND tEncounter.[ProviderId] = cs.[STAFF_CODE] AND CAST(tEncounter.[EncounterDate] AS DATE) = CAST(cs.[DATE_STAMP] AS DATE)) encounter
WHERE sor.ClinicalText is not null

INSERT INTO dbo.PatientClinicalNoteText ([Id], [ClinicalNoteText])
		SELECT pcn.PatientClinicalNoteTextId, sor.ClinicalText
		FROM PatientClinicalNote pcn
		JOIN #StagedOrthoRecords sor on sor.CHART_REF = pcn.MigrationSource7Id

drop table #OrthoColumns
drop table #StagedOrthoRecords
GO

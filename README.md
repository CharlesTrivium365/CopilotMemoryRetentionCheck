# CopilotMemoryRetentionCheck

Script PowerShell en lecture seule qui liste les politiques de rétention Purview des applications IA dans ton locataire et signale celles qui mentionnent Copilot.

## À quoi sert l'outil

Le 18 novembre 2026 pendant Microsoft Ignite 2026, Microsoft a présenté de nouveaux ajouts à la mémoire de Work IQ : mémoire dans les apps Microsoft 365, citations de mémoire, style d'écriture des courriels et lecture du profil de mémoire par le MCP de Work IQ. Côté administration, le réglage Enhanced Personalization est activé par défaut. Il peut être désactivé pour tout le locataire ou pour certains utilisateurs à l'aide d'un groupe Microsoft Entra.

Une partie du profil de mémoire vient de l'historique des conversations Copilot. Il vaut donc la peine de savoir quelle politique de rétention Purview s'applique à ces interactions. Selon la documentation Purview, les politiques pour Copilot sont maintenant séparées de celles des conversations Teams avec les emplacements Microsoft Copilot experiences, Enterprise AI apps et Other AI apps. Elles se lisent avec `Get-AppRetentionCompliancePolicy`.

L'outil :

- importe le module ExchangeOnlineManagement et ouvre une session Security & Compliance PowerShell avec `Connect-IPPSSession` ;
- lit les politiques avec `Get-AppRetentionCompliancePolicy` ;
- cherche le texte « Copilot » (ou un autre motif) dans toutes les propriétés de chaque politique ;
- retourne un objet PowerShell par politique ;
- écrit au besoin un rapport HTML simple sur le poste local.

Aucune modification n'est faite dans le locataire. L'outil ne contient donc aucune action qui exigerait un paramètre `-Apply`. Le seul changement d'état possible est l'écriture du rapport HTML local : il passe par `ShouldProcess` et accepte `-WhatIf` ainsi que `-Confirm`.

## Prérequis

- Windows PowerShell 5.1 ou PowerShell 7.
- Une version récente du module ExchangeOnlineManagement qui fournit `Get-AppRetentionCompliancePolicy`.
- Un compte avec un rôle Purview qui donne accès en lecture aux politiques de rétention.
- Aucune permission Microsoft Graph n'est nécessaire.

## Installation

1. Télécharge ou clone ce dépôt.
2. Installe ou mets à jour le module ExchangeOnlineManagement depuis PowerShell Gallery.
3. Ouvre une console PowerShell dans le dossier du dépôt.

## Exemples d'utilisation

Lecture des politiques avec une ligne de synthèse :

```powershell
.\Get-CopilotMemoryRetention.ps1 -InformationAction Continue
```

Lecture et rapport HTML :

```powershell
.\Get-CopilotMemoryRetention.ps1 -HtmlReportPath .\copilot-retention.html
```

Réutilisation d'une session déjà ouverte et filtre sur un motif plus précis :

```powershell
.\Get-CopilotMemoryRetention.ps1 -SkipConnection -Pattern 'M365Copilot' | Where-Object -Property MentionsPattern -EQ $true
```

Simulation de l'écriture du rapport :

```powershell
.\Get-CopilotMemoryRetention.ps1 -HtmlReportPath .\copilot-retention.html -WhatIf
```

Aide complète :

```powershell
Get-Help .\Get-CopilotMemoryRetention.ps1 -Full
```

## Paramètres

- `-SkipConnection` : n'importe pas le module et n'appelle pas `Connect-IPPSSession` quand une session est déjà ouverte.
- `-Pattern` : texte recherché sans égard à la casse dans les propriétés de chaque politique. Valeur par défaut : Copilot.
- `-HtmlReportPath` : chemin du rapport HTML local à écrire.

## Exemple de sortie

L'exemple suivant est fictif. Il sert seulement à montrer la forme de la sortie. Les noms de politiques et les propriétés trouvées dépendent de ton locataire et de la version du module.

```text
PS> .\Get-CopilotMemoryRetention.ps1 -InformationAction Continue | Format-Table PolicyName, MentionsPattern, MatchedProperties

3 app retention policy(ies) read; 1 mention 'Copilot'.

PolicyName                    MentionsPattern MatchedProperties
----------                    --------------- -----------------
Exemple Copilot 7 ans         True            Name, Applications
Exemple Apps IA autres        False
Exemple Apps IA entreprise    False
```

Quand aucune politique ne mentionne le motif, le script affiche un avertissement : les conversations qui alimentent la mémoire ne sont alors encadrées par aucune politique de rétention d'application.

Chaque objet retourné contient aussi la propriété `Policy` avec l'objet original de `Get-AppRetentionCompliancePolicy` pour une analyse plus poussée.

## Limites connues

- Ni le billet de Microsoft ni la documentation Purview ne disent comment la rétention interagit avec la mémoire de Work IQ. L'outil donne une photo de ta gouvernance et non une réponse à cette question.
- La détection repose sur la présence d'un texte dans les propriétés des politiques. Une politique peut être signalée parce que son nom contient Copilot sans viser réellement les expériences Copilot. Vérifie toujours le détail.
- L'outil ne lit pas l'état du réglage Enhanced Personalization. Le billet ne donne ni chemin de menu ni API pour ce réglage.
- L'outil ne crée pas le groupe Microsoft Entra d'exclusion. Cette étape reste manuelle.
- L'outil n'inventorie pas les agents autorisés à lire le profil de mémoire par le MCP de Work IQ. Le billet ne décrit pas qui accorde cette autorisation ni comment la révoquer.
- La création d'une politique avec `New-AppRetentionCompliancePolicy` est en préversion. Elle n'est pas prise en charge par l'outil.
- Le billet ne parle ni de licences ni de calendrier par région pour les nouvelles fonctions de mémoire.
- Les messages du script sont en anglais pour garder un fichier en ASCII qui passe Invoke-ScriptAnalyzer sans avertissement d'encodage.

## Liens

- Article : [Mémoire de Copilot dans Work IQ : décider qui garde Enhanced Personalization](https://trivium365.com/blog/memoire-copilot-work-iq-enhanced-personalization/)
- Microsoft : [The End of Starting Over: How Work IQ helps Copilot understand you and your work](https://techcommunity.microsoft.com/blog/microsoft-copilot-blog/the-end-of-starting-over-how-work-iq-helps-copilot-understand-you-and-your-work/4571169)
- Microsoft Learn : [Rétention pour Copilot dans Microsoft Purview](https://learn.microsoft.com/fr-fr/purview/retention-policies-copilot)

## Licence

MIT. Voir le fichier LICENSE.


## Démonstration en vidéo

https://www.youtube.com/watch?v=wxP_N8vF_H4

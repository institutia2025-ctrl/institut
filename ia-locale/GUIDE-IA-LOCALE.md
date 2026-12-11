# IA locale débridée sur l'Acer : mode d'emploi

*Vérifié le 11/12/2026. Les noms de modèles et tailles de fichiers viennent directement de Hugging Face.*

## Étape 1 : diagnostic (2 min, ne touche à rien)

1. Copie le dossier `ia-locale` sur l'Acer.
2. Double-clique sur `LANCER-diagnostic.bat`.
   Si Windows affiche « Windows a protégé votre PC » : **Informations complémentaires → Exécuter quand même**.
3. Le rapport `diagnostic-ia-locale.txt` arrive sur le Bureau. Copie-colle-le dans la conversation.

Le script **lit** seulement : machine, carte graphique, mémoire, disques, logiciels IA présents, modèles déjà téléchargés, fichiers Wikipédia hors ligne. Il compare aussi tes versions aux dernières versions publiées sur GitHub.

## Étape 2 : ordre d'installation

| # | Outil | Obligatoire ? | Pourquoi |
|---|---|---|---|
| 1 | Pilote de la carte graphique à jour | oui | sans lui, le modèle tourne sur le processeur (lent) |
| 2 | **Ollama** ([ollama.com](https://ollama.com)) | oui | le moteur ; il a déjà sa propre fenêtre de discussion |
| 3 | **Modèle débridé** | oui | une seule commande, donnée par le diagnostic |
| 4 | AnythingLLM ([anythingllm.com](https://anythingllm.com)) | option | lire tes documents + recherche web ; installeur Windows simple, sans Docker |
| 5 | Open WebUI ([openwebui.com](https://openwebui.com)) | option | même usage, mais demande Docker ou Python : à prendre seulement si AnythingLLM ne suffit pas |
| 6 | Kiwix ([kiwix.org](https://kiwix.org)) + fichier Wikipédia FR | option | Wikipédia hors ligne ; la version complète avec images pèse plusieurs dizaines de Go, la version sans images (« nopic ») est bien plus légère |
| 7 | CanIRun.ai ([canirun.ai](https://www.canirun.ai)) | option | second avis dans le navigateur ; c'est une estimation, pas une garantie |

## Heretic : inutile de le lancer toi-même

- Heretic est l'outil qui retire les refus d'un modèle. Son auteur l'a **archivé le 28/11/2026** : la dernière version est la 2.1.0. Je n'ai trouvé cette info que dans des sources secondaires ; le diagnostic la revérifie sur GitHub.
- Des centaines de modèles **déjà passés par Heretic** sont sur Hugging Face, au format `.gguf`, prêts pour Ollama.
- Pour le lancer toi-même, il faut charger le modèle d'origine non compressé, soit environ 2 Go par milliard de paramètres (un modèle 8B fait environ 16 Go), avec PyTorch. Un portable classique ne le fait pas pour plus de 4B. Je n'ai pas vérifié si Heretic sait compresser le modèle au chargement.

## Modèles débridés vérifiés (format Q4, bon compromis)

| Mémoire de la carte graphique dédiée | Modèle (Hugging Face) | Fichier |
|---|---|---|
| aucune carte, ou < 7 Go | `mradermacher/DeepSeek-V4-Pro-Qwen3.5-4B-UNCENSORED-heretic-GGUF` | 2,8 Go |
| 7 à 9 Go | `mradermacher/Qwen3.8-9B-Distill-uncensored-heretic-GGUF` | 5,8 Go |
| 9 à 18 Go | `culturerevolt/gemma-4-12b-heretic-abliterated-GGUF` | 7,4 Go |
| 18 Go et plus | `llmfan46/gemma-4-26B-A4B-it-ultra-uncensored-heretic-GGUF` | 16,8 Go |

Commande, une fois Ollama installé :

```
ollama run hf.co/<nom-du-modele>:Q4_K_M
```

## Limites, sans détour

- Ce sont des modèles **communautaires**, pas officiels. La qualité varie : il faut les tester.
- « Débridé » veut dire qu'il ne refuse plus. Il n'est pas plus intelligent, et il peut se tromper avec aplomb.
- Si Ollama répond « architecture inconnue », mets Ollama à jour. Si ça bloque encore, **LM Studio** lit les mêmes fichiers `.gguf`.

## Pour que Claude regarde l'Acer directement la prochaine fois

Installe l'appli Claude Desktop sur l'Acer, puis va dans **Réglages → Claude Code → Remote Control** et partage un dossier : pas tout le dossier utilisateur, un dossier précis. Une session Claude dans le cloud pourra alors demander à l'utiliser, et tu valideras sur le PC.

## Sources

- [Heretic archivé (ai-tldr)](https://ai-tldr.dev/releases/p-e-w-heretic-archived/) · [dépôt GitHub](https://github.com/p-e-w/heretic) · [miroir Codeberg](https://codeberg.org/p-e-w/heretic)
- [CanIRun.ai (revue)](https://runaihome.com/blog/canirun-ai-local-llm-hardware-checker-review-2026/)
- [Versions Ollama](https://github.com/ollama/ollama/releases) · [Ollama sur Wikipédia](https://en.wikipedia.org/wiki/Ollama)
- Hugging Face : listes de modèles et de fichiers lues directement le 11/12/2026

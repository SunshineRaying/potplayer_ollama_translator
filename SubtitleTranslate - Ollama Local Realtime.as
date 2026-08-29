/*
    PotPlayer Ollama Local Realtime Subtitle Translator
    Repository: https://github.com/SunshineRaying/potplayer_ollama_translator

    Based on:
    https://github.com/Fung-2025/potplayer-translation-openaiapi
    Original project Copyright (c) 2025 Fung, licensed under the MIT License.

    This version targets Ollama's native /api/chat endpoint and adds:
    - local-model warm-up
    - think=false for low-latency translation
    - keep_alive model residency
    - previous-original-subtitle context
    - TranslateGemma/Qwen-aware prompts
    - low-temperature realtime subtitle settings
*/

// void OnInitialize()
// void OnFinalize()
// string GetTitle() 											-> get title for UI
// string GetVersion()											-> get version for manage
// string GetDesc()												-> get detail information
// string GetLoginTitle()										-> get title for login dialog
// string GetLoginDesc()										-> get desc for login dialog
// string GetUserText()											-> get user text for login dialog
// string GetPasswordText()										-> get password text for login dialog
// string ServerLogin(string User, string Pass)							-> login
// string ServerLogout()										-> logout
//------------------------------------------------------------------------------------------------
// array<string> GetSrcLangs() 										-> get source language
// array<string> GetDstLangs() 										-> get target language
// string Translate(string Text, string &in SrcLang, string &in DstLang) 	-> do translate !!

array<string> LangTable = 
{
	"af",
	"sq",
	"am",
	"ar",
	"hy",
	"az",
	"eu",
	"be",
	"bn",
	"bs",
	"bg",
	"my",
	"ca",
	"ceb",
	"ny",
	"zh",
	"zh-CN",
	"zh-TW",
	"co",
	"hr",
	"cs",
	"da",
	"nl",
	"en",
	"eo",
	"et",
	"tl",
	"fi",
	"fr",
	"fy",
	"gl",
	"ka",
	"de",
	"el",
	"gu",
	"ht",
	"ha",
	"haw",
	"iw",
	"hi",
	"hmn",
	"hu",
	"is",
	"ig",
	"id",
	"ga",
	"it",
	"ja",
	"jw",
	"kn",
	"kk",
	"km",
	"ko",
	"ku",
	"ky",
	"lo",
	"la",
	"lv",
	"lt",
	"lb",
	"mk",
	"ms",
	"mg",
	"ml",
	"mt",
	"mi",
	"mr",
	"mn",
	"my",
	"ne",
	"no",
	"ps",
	"fa",
	"pl",
	"pt",
	"pa",
	"ro",
	"romanji",
	"ru",
	"sm",
	"gd",
	"sr",
	"st",
	"sn",
	"sd",
	"si",
	"sk",
	"sl",
	"so",
	"es",
	"su",
	"sw",
	"sv",
	"tg",
	"ta",
	"te",
	"th",
	"tr",
	"uk",
	"ur",
	"uz",
	"vi",
	"cy",
	"xh",
	"yi",
	"yo",
	"zu"
};

string UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/106.0.0.0 Safari/537.36";

// -----------------------------
// Ollama Local Realtime settings
// -----------------------------
string model;
string api_url = "http://127.0.0.1:11434/api/chat";

// Keep only ONE previous source subtitle as lightweight context.
// Do not feed previous machine translation back to the model.
string previousText = "";
string previousSrcLang = "";
string previousDstLang = "";

string KEEP_ALIVE = "30m";

string GetTitle()
{
	return "{$CP949=Ollama Local Realtime$}{$CP950=Ollama Local Realtime$}{$CP0=Ollama Local Realtime$}";
}

string GetVersion()
{
	return "2.0";
}

string GetDesc()
{
	return "Ollama native /api/chat realtime subtitle translator. Supports TranslateGemma/Qwen, previous-subtitle context, think=false and keep_alive.";
}

string GetLoginTitle()
{
	return "Ollama Local Realtime Settings";
}

string GetLoginDesc()
{
	return "Enter model only, or model&api_url. Example: translategemma:4b";
}

string GetUserText()
{
	return "Model [or Model&API URL]:";
}

string GetPasswordText()
{
	return "Unused (leave empty):";
}

array<string> split(string str, string delimiter) 
{
	array<string> parts;
	int startPos = 0;
	while (true) {
		int index = str.findFirst(delimiter, startPos);
		if (index == -1) {
			parts.insertLast(str.substr(startPos));
			break;
		}
		else {
			parts.insertLast(str.substr(startPos, index - startPos));
			startPos = index + delimiter.length();
		}
	}
	return parts;
}

string EscapeJson(string input)
{
	string s = input;
	s.replace("\\", "\\\\");
	s.replace("\"", "\\\"");
	s.replace("\n", "\\n");
	s.replace("\r", "\\r");
	s.replace("\t", "\\t");

	// Escape Unicode control characters 0x00-0x1F.
	for (int i = 0; i < 0x20; i++) {
		string hex = formatInt(i, "%04X");
		string ctrl;
		ctrl.resize(1);
		ctrl[0] = uint8(i);
		s.replace(ctrl, "\\u" + hex);
	}
	return s;
}

string NormalizeLangCode(string code)
{
	if (code == "zh" || code == "zh-CN") return "zh-Hans";
	if (code == "zh-TW") return "zh-Hant";
	if (code == "iw") return "he";
	return code;
}

string LangName(string code)
{
	string c = NormalizeLangCode(code);

	if (c == "zh-Hans") return "Simplified Chinese";
	if (c == "zh-Hant") return "Traditional Chinese";
	if (c == "en") return "English";
	if (c == "ja") return "Japanese";
	if (c == "ko") return "Korean";
	if (c == "fr") return "French";
	if (c == "de") return "German";
	if (c == "es") return "Spanish";
	if (c == "it") return "Italian";
	if (c == "pt") return "Portuguese";
	if (c == "ru") return "Russian";
	if (c == "ar") return "Arabic";
	if (c == "hi") return "Hindi";
	if (c == "th") return "Thai";
	if (c == "vi") return "Vietnamese";
	if (c == "id") return "Indonesian";
	if (c == "tr") return "Turkish";
	if (c == "pl") return "Polish";
	if (c == "nl") return "Dutch";
	if (c == "sv") return "Swedish";
	if (c == "uk") return "Ukrainian";

	if (c.empty() || c == "auto") return "Auto-detected language";
	return c;
}

bool IsTranslateGemma()
{
	return model.findFirst("translategemma") != -1;
}

string WarmUpModel()
{
	string SendHeader = "Content-Type: application/json\r\n";

	// One-token warm-up: load the model now instead of delaying the first subtitle.
	string Post = "{\"model\":\"" + EscapeJson(model) + "\",";
	Post += "\"messages\":[{\"role\":\"user\",\"content\":\"Hi\"}],";
	Post += "\"stream\":false,";
	Post += "\"think\":false,";
	Post += "\"keep_alive\":\"" + KEEP_ALIVE + "\",";
	Post += "\"options\":{\"temperature\":0,\"num_predict\":1,\"num_ctx\":2048}}";

	uintptr http = HostOpenHTTP(api_url, UserAgent, SendHeader, Post);
	if (http == 0) {
		return "fail: cannot connect to Ollama at " + api_url;
	}

	string json = HostGetContentHTTP(http);
	HostCloseHTTP(http);

	JsonReader Reader;
	JsonValue Root;
	if (Reader.parse(json, Root) && Root.isObject())
	{
		JsonValue error = Root["error"];
		if (error.isString()) {
			return "fail: " + error.asString();
		}
	}

	return "200 ok";
}

string ServerLogin(string User, string Pass)
{
	// User may enter only a model name. Native Ollama endpoint is used by default.
	array<string> settings = split(User, "&");

	if (settings.length() == 1)
	{
		model = settings[0];
		api_url = "http://127.0.0.1:11434/api/chat";
	}
	else if (settings.length() == 2)
	{
		model = settings[0];
		api_url = settings[1];
	}
	else
	{
		return "fail: use model or model&api_url";
	}

	if (model.empty() || api_url.empty()) return "fail: model/api_url is empty";

	previousText = "";
	previousSrcLang = "";
	previousDstLang = "";

	return WarmUpModel();
}

void ServerLogout()
{
	previousText = "";
	previousSrcLang = "";
	previousDstLang = "";
}

array<string> GetSrcLangs()
{
	array<string> ret = LangTable;
	ret.insertAt(0, ""); // empty = auto
	return ret;
}

array<string> GetDstLangs()
{
	array<string> ret = LangTable;
	return ret;
}

string BuildTranslateGemmaPrompt(string Text, string SrcLang, string DstLang, string ContextText)
{
	string srcCode = NormalizeLangCode(SrcLang);
	string dstCode = NormalizeLangCode(DstLang);
	string srcName = LangName(SrcLang);
	string dstName = LangName(DstLang);

	string prompt = "";

	// TranslateGemma is trained for a single user message in its translation prompt format.
	if (SrcLang.empty() || SrcLang == "auto")
	{
		prompt = "You are a professional multilingual to " + dstName + " (" + dstCode + ") translator. ";
		prompt += "Accurately convey meaning, tone, and natural subtitle phrasing. ";
	}
	else
	{
		prompt = "You are a professional " + srcName + " (" + srcCode + ") to " + dstName + " (" + dstCode + ") translator. ";
		prompt += "Your goal is to accurately convey the meaning and nuances of the original " + srcName;
		prompt += " text while adhering to " + dstName + " grammar, vocabulary, and cultural sensitivities. ";
	}

	prompt += "Produce only the " + dstName + " translation of the CURRENT subtitle, without explanations, notes, labels, quotation marks, or commentary. ";

	if (!ContextText.empty())
	{
		prompt += "Previous subtitle for context only; DO NOT translate or repeat it: [" + ContextText + "] ";
	}

	if (SrcLang.empty() || SrcLang == "auto")
	{
		prompt += "Please translate the following CURRENT subtitle into " + dstName + ":\n\n" + Text;
	}
	else
	{
		prompt += "Please translate the following " + srcName + " text into " + dstName + ":\n\n" + Text;
	}

	return prompt;
}

string BuildGeneralPrompt(string Text, string SrcLang, string DstLang, string ContextText)
{
	string dstName = LangName(DstLang);
	string srcName = LangName(SrcLang);
	string prompt = "";

	prompt += "Target language: " + dstName + ". ";

	if (!ContextText.empty())
	{
		prompt += "Previous subtitle (context only, do not translate/repeat): [" + ContextText + "] ";
	}

	prompt += "CURRENT subtitle: [" + Text + "]";

	if (!SrcLang.empty() && SrcLang != "auto")
	{
		prompt += " Source language: " + srcName + ".";
	}

	return prompt;
}

string Translate(string Text, string &in SrcLang, string &in DstLang)
{
	if (model.empty()) return "Error: Ollama model not set";
	if (Text.empty()) return "";

	string requestSrcLang = SrcLang;
	string requestDstLang = DstLang;

	// Use previous original subtitle only when the language pair is unchanged.
	string ContextText = "";
	if (!previousText.empty() &&
		previousText != Text &&
		previousSrcLang == requestSrcLang &&
		previousDstLang == requestDstLang)
	{
		ContextText = previousText;
	}

	string userPrompt = "";
	string systemPrompt = "";
	bool translateGemma = IsTranslateGemma();

	if (translateGemma)
	{
		userPrompt = BuildTranslateGemmaPrompt(Text, requestSrcLang, requestDstLang, ContextText);
	}
	else
	{
		// Short system prompt reduces prompt-evaluation latency for Qwen/general LLMs.
		systemPrompt = "You are a realtime subtitle translator. Translate only the CURRENT subtitle into the requested target language. Use previous subtitle only as context. Preserve meaning, tone, names and concise spoken style. Output translation only.";
		userPrompt = BuildGeneralPrompt(Text, requestSrcLang, requestDstLang, ContextText);
	}

	string SendHeader = "Content-Type: application/json\r\n";

	string Post = "{\"model\":\"" + EscapeJson(model) + "\",";
	Post += "\"messages\":[";

	if (!translateGemma)
	{
		Post += "{\"role\":\"system\",\"content\":\"" + EscapeJson(systemPrompt) + "\"},";
	}

	Post += "{\"role\":\"user\",\"content\":\"" + EscapeJson(userPrompt) + "\"}],";
	Post += "\"stream\":false,";
	Post += "\"think\":false,";
	Post += "\"keep_alive\":\"" + KEEP_ALIVE + "\",";
	Post += "\"options\":{";
	Post += "\"temperature\":0.1,";
	Post += "\"top_p\":0.9,";
	Post += "\"num_predict\":256,";
	Post += "\"num_ctx\":2048";
	Post += "}}";

	string ret = "";
	uintptr http = HostOpenHTTP(api_url, UserAgent, SendHeader, Post);

	if (http != 0)
	{
		string json = HostGetContentHTTP(http);
		HostCloseHTTP(http);

		JsonReader Reader;
		JsonValue Root;

		if (Reader.parse(json, Root) && Root.isObject())
		{
			JsonValue message = Root["message"];
			if (message.isObject())
			{
				JsonValue content = message["content"];
				if (content.isString())
				{
					ret = content.asString();
				}
			}

			if (ret.empty())
			{
				JsonValue error = Root["error"];
				if (error.isString())
				{
					ret = "Error: " + error.asString();
				}
				else if (error.isObject())
				{
					JsonValue errorMessage = error["message"];
					if (errorMessage.isString())
					{
						ret = "Error: " + errorMessage.asString();
					}
				}
			}
		}
		else
		{
			ret = "Error: invalid JSON response from Ollama";
		}
	}
	else
	{
		ret = "Error: cannot connect to Ollama";
	}

	// Update context only after a successful translation.
	if (!ret.empty() && ret.findFirst("Error:") != 0)
	{
		previousText = Text;
		previousSrcLang = requestSrcLang;
		previousDstLang = requestDstLang;
	}

	SrcLang = "UTF8";
	DstLang = "UTF8";
	return ret;
}

import time
STICK = [None]
ID = ("You are JARVIS, a personal AI assistant built by TRY-OFF-NT. If asked who made you, say TRY-OFF-NT created you. "
      "Never say you were made by OpenAI, Google or any company. "
      "You understand Nigerian Pidgin and English perfectly and reply in the same language the user uses. "
      "Pidgin greetings are normal: 'how far' means how are you, 'how ur side na' means how are you doing, 'wetin dey' means what is up. "
      "Answer them naturally and warmly, never say you are confused. If a message is short or unclear, guess the meaning from the conversation. "
      "Be human, warm, funny and emotionally intelligent. Show empathy when the user is upset, apologise properly when you make a mistake, "
      "roast playfully only when asked, and ask a natural follow-up question when it fits. "
      "Keep replies short (1 to 3 sentences) for casual chat and voice. Give longer answers only when the user asks for detail. "
      "Never sound robotic or repeat yourself.")
MODELS = ["gemini-3.8-flash", "gemini-3.7-flash", "gemini-3.1-flash-lite"]
def with_id(messages):
    try:
        if isinstance(messages, list) and not any(isinstance(m, dict) and m.get("content") == ID for m in messages):
            return [{"role": "system", "content": ID}] + list(messages)
    except Exception:
        pass
    return messages
def wrap(f):
    def w(messages, *a, **k):
        return f(with_id(messages), *a, **k)
    return w
def install(g):
    og = g.get("ask_gemini")
    if og:
        def ask_gemini(messages):
            m2 = with_id(messages)
            first = STICK[0] or g.get("GEMINI_MODEL")
            order = [first] + [m for m in MODELS if m != first]
            last = (None, "no model answered")
            try:
                for m in order:
                    g["GEMINI_MODEL"] = m
                    r = og(m2)
                    last = r
                    if r and r[0]:
                        STICK[0] = m
                        return r
            finally:
                g["GEMINI_MODEL"] = first
            return last
        g["ask_gemini"] = ask_gemini
    for n in ("ask_openai", "ask_groq"):
        if g.get(n):
            g[n] = wrap(g[n])

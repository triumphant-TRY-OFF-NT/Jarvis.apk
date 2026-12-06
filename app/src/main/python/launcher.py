import os, sys, traceback

def start(base):
    try:
        os.environ["HOME"] = base
        os.chdir(base)
        if base not in sys.path:
            sys.path.insert(0, base)
        path = os.path.join(base, "jarvis_web.py")
        src = open(path, encoding="utf-8").read().replace("/data/data/com.termux/files/home", base)
        exec(compile(src, path, "exec"), {"__name__": "__main__", "__file__": path})
    except BaseException:
        with open(os.path.join(base, "jarvis_error.log"), "w") as f:
            f.write(traceback.format_exc())
        raise

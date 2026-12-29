---
name: poweroff
description: Power off the software factory server. Every live session ends, and the laptop stays off until someone switches it on by hand. Use only when the person asks to power off or shut down the server.
---

# Power off

1. Run `factory-ctl status` and tell the person how many live sessions will
   end, this admin session included.
2. Warn them: someone has to go to the laptop and switch it on by hand, with its
   power button. Nothing can do it remotely, not even this agent.
3. Tell them this session ends with the poweroff, and ask for a clear yes.
   Anything else: change nothing.
4. Run `factory-ctl poweroff` and stop: it returns at once and the session
   may die before any later message reaches the phone.

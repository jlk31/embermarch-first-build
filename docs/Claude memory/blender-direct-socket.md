---
name: blender-direct-socket
description: Blender MCP connector times out; drive Blender via emb_notes/tools/blender_exec.py socket helper instead
metadata:
  node_type: memory
  type: reference
  originSessionId: 242378c9-e26a-47c1-bae3-0eb02dbeca6c
  modified: 2026-12-04T16:59:44.208Z
---

The Claude "Blender" desktop connector connects to the user's Blender add-on (127.0.0.1:9876) but every call times out (protocol mismatch). The add-on itself works: send `{"type":"execute_code","params":{"code":...}}` over the socket.

**How to apply:** use `python C:\Users\roman\Pictures\Embermarch\emb_notes\tools\blender_exec.py <script.py>`; don't retry the mcp__Blender__* tools. Related: [[embermarch-emb-reboot]].

Permission (owner, 2026-12-04): the owner's Blender may be used; if it closes, I may restart it and reconnect it to the MCP. Background command-line Blender stays the default for room builds.

Crash (2026-12-02, BKE_base_eval_flags access violation): never call bpy.ops after creating/deleting scenes or objects in the same socket call; prefer bpy.data/bmesh, view_layer.update() before ops, one asset and one scene per call, save after each asset. Rules in emb_notes/UNFINISHED.md.

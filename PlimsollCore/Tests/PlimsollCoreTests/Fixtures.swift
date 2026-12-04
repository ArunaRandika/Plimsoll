import Foundation
import Testing

let fixture = """
You are currently using your subscription to power your Claude Code usage

Current session: 2% used · resets Dec 4 at 12:19am (America/Los_Angeles)
Current week (all models): 13% used · resets Dec 7 at 10:59am (America/Los_Angeles)
Current week (Fable): 3% used · resets Dec 7 at 10:59am (America/Los_Angeles)

What's contributing to your usage?
Approximate · sessions on this machine only · shares overlap

Last 24h · 49 requests · 3 sessions
  63%  Turn off skills you don't use · 19k tokens per request
  Top MCP servers: claude.ai Figma 6%

Last 7d · 49 requests · 3 sessions
  63%  Turn off skills you don't use · 19k tokens per request
  Top MCP servers: claude.ai Figma 6%
"""

/// 2026-12-04 10:00 in Colombo, i.e. Dec 3 20:30 in Los Angeles.
let fixtureNow = iso("2026-12-04T04:30:00Z")

func iso(_ s: String) -> Date { try! Date.ISO8601FormatStyle().parse(s) }

func envelope(isError: Bool = false, subtype: String = "success", command: String? = "usage",
              result: String? = fixture, expires: String? = "2026-12-09T00:00:00Z") -> Data {
    var json: [String: Any] = ["is_error": isError, "subtype": subtype, "total_cost_usd": 0]
    json["local_command"] = command
    json["result"] = result
    json["credential_expires_at"] = expires
    return try! JSONSerialization.data(withJSONObject: json)
}

export const V2_TOOLS = [
  {
    name: "Web Search",
    desc: "Live web results across supported models",
    color: "#38BDF8",
    toggleAt: 38,
  },
  {
    name: "Web Fetch",
    desc: "Read public webpages locally — zero search fee",
    color: "#34D399",
    toggleAt: 56,
  },
  {
    name: "Saved Memories",
    desc: "Remember preferences across every provider",
    color: "#B783F2",
    toggleAt: 74,
  },
  {
    name: "Reference Past Chats",
    desc: "Recall earlier conversations locally via FTS5",
    color: "#F59E0B",
    toggleAt: 92,
  },
] as const;

export const V2_PRIVACY_POINTS = [
  "Keys in Apple Keychain.",
  "Chats, projects & files on-device.",
  "Direct TLS from your iPhone to your provider.",
] as const;

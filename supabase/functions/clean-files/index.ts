// Removes uploaded files that no lesson and no course uses any more, for
// example after a course or an account was deleted. A deleted row leaves its
// file behind, because only the storage service can remove files.
//
// Called once a day by .github/workflows/keep-awake.yml. Anyone who is signed
// in may call it: it takes no input, and only ever removes files that nobody
// can open.

const headers = {
  "Content-Type": "application/json",
  apikey: Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  Authorization: `Bearer ${Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")}`,
};
const url = Deno.env.get("SUPABASE_URL");

Deno.serve(async () => {
  try {
    const found = await fetch(`${url}/rest/v1/rpc/unused_course_files`, {
      method: "POST",
      headers,
      body: "{}",
      signal: AbortSignal.timeout(20_000),
    });
    if (!found.ok) throw new Error(`list ${found.status}`);
    const files: string[] = await found.json();
    if (files.length > 0) {
      const removed = await fetch(`${url}/storage/v1/object/course-files`, {
        method: "DELETE",
        headers,
        body: JSON.stringify({ prefixes: files }),
        signal: AbortSignal.timeout(60_000),
      });
      if (!removed.ok) throw new Error(`remove ${removed.status}`);
    }
    return Response.json({ removed: files.length });
  } catch (error) {
    console.error("Clean-up failed:", (error as Error).message);
    return Response.json({ problem: "unavailable" }, { status: 503 });
  }
});

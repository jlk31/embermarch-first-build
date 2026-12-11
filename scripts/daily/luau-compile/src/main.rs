//! Compiles every Luau file given (or found under the given folders) with the real Luau
//! compiler and reports syntax errors. The offline stand-in for Studio's "scripts compile" check:
//! it does not run code or check types. Exit 0 only when every file compiles.
use std::{env, fs, path::Path, process::exit};

fn collect(p: &Path, out: &mut Vec<std::path::PathBuf>) {
    if p.is_dir() {
        let mut entries: Vec<_> = fs::read_dir(p).expect("read dir").flatten().map(|e| e.path()).collect();
        entries.sort();
        for e in entries { collect(&e, out); }
    } else if matches!(p.extension().and_then(|e| e.to_str()), Some("luau") | Some("lua")) {
        out.push(p.to_path_buf());
    }
}

fn main() {
    let mut files = Vec::new();
    for a in env::args().skip(1) { collect(Path::new(&a), &mut files); }
    if files.is_empty() { eprintln!("no Luau files found"); exit(2); }
    let lua = mlua::Lua::new();
    let mut failed = 0;
    for f in &files {
        let src = fs::read(f).expect("read file");
        if let Err(e) = lua.load(&src[..]).set_name(f.display().to_string()).into_function() {
            failed += 1;
            println!("FAIL {}: {}", f.display(), e);
        }
    }
    println!("{} file(s) compiled, {} failed", files.len(), failed);
    exit(if failed == 0 { 0 } else { 1 });
}

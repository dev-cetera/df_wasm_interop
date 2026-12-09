(() => {
  const interop = {
    _modules: new Map(),
    async loadModule(jsPath) {
      if (this._modules.has(jsPath)) {
        return;
      }
      try {
        const absoluteJsPath = new URL(jsPath, document.baseURI).href;
        const module = await import(absoluteJsPath);
        const absoluteWasmPath = new URL(
          jsPath.replace(/\.js$/, '_bg.wasm'),
          document.baseURI
        ).href;

        // wasm-bindgen 0.2.93+ takes `{ module_or_path }` and warns about a
        // bare path; older glue only takes the bare path.
        const init = module.default;
        if (init.toString().includes('module_or_path')) {
          await init({ module_or_path: absoluteWasmPath });
        } else {
          await init(absoluteWasmPath);
        }

        this._modules.set(jsPath, module);
        console.log(`Successfully loaded WASM module from: ${absoluteJsPath}`);

      } catch (e) {
        console.error(`Failed to load WASM module from ${jsPath}:`, e);
        throw e;
      }
    },
    getModule(jsPath) {
      return this._modules.get(jsPath);
    },
  };
  window.flutter_wasm_interop = interop;
})();
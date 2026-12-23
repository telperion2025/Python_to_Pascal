{ BaseManager.register: a type for the server, and a class for its proxies;
  for the start method spawn before MpFreezeSupport }
procedure MpRegisterManaged(const TypeId: string; AClass: TMpManagedClass;
  AProxy: TMpProxyClass = nil); overload;
procedure MpRegisterManaged(const TypeId: string; AFactory: TMpFactory;
  AProxy: TMpProxyClass = nil); overload;

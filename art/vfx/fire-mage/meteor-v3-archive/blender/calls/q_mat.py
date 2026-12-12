for mn in ("FM_MeteorCrust", "FM_MeteorCore"):
    m = D.materials[mn]
    print("==", mn)
    for n in m.node_tree.nodes:
        extra = ""
        if n.type in ('TEX_VORONOI', 'TEX_NOISE', 'TEX_MUSGRAVE'):
            extra = {i.name: (round(i.default_value, 3) if isinstance(i.default_value, float) else None) for i in n.inputs if not i.is_linked and hasattr(i, 'default_value') and isinstance(i.default_value, float)}
        print(n.type, n.name, extra)
    for l in m.node_tree.links:
        print("  ", l.from_node.name, l.from_socket.name, "->", l.to_node.name, l.to_socket.name)

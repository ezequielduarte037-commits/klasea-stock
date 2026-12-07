import { useState } from "react";

export default function FotoItemCompra({ urls, nombre, onOpen, className }) {
  const [fallidas, setFallidas] = useState([]);
  const [cargada, setCargada] = useState(null);
  const url = urls?.find((candidate) => !fallidas.includes(candidate));
  if (!url) return null;

  const foto = (
    <img
      key={url}
      className={className}
      src={url}
      alt={nombre}
      loading="lazy"
      onLoad={onOpen ? () => setCargada(url) : undefined}
      onError={() => setFallidas((prev) => [...prev, url])}
    />
  );
  if (!onOpen) return foto;

  return (
    <button type="button" className="cmp-foto-item-zoom" disabled={cargada !== url} aria-label={`Ampliar foto de ${nombre}`} onClick={() => onOpen({ url, name: nombre })}>
      {foto}
    </button>
  );
}

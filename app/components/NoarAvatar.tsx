/** Cartoon Noar: light-brown crew cut, black hoodie, silver chain and gold chest emblem. */
export default function NoarAvatar({ size = 52 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" role="img" aria-label="Noar">
      <circle cx="32" cy="32" r="32" fill="#2ec4b6" />
      {/* hoodie, chain and emblem */}
      <path d="M8 64c1-13 10-19 24-19s23 6 24 19z" fill="#1f1f22" />
      <path d="M22 46c3 6 7 9 10 10 3-1 7-4 10-10" fill="none" stroke="#d9dde3" strokeWidth="1.2" />
      <circle cx="32" cy="60" r="4.5" fill="#d4af37" />
      {/* neck, ears, face */}
      <rect x="27" y="38" width="10" height="9" rx="3" fill="#ebb995" />
      <ellipse cx="17.5" cy="29" rx="3.2" ry="4.4" fill="#ebb995" />
      <ellipse cx="46.5" cy="29" rx="3.2" ry="4.4" fill="#ebb995" />
      <ellipse cx="32" cy="28" rx="14.5" ry="15.5" fill="#f2c6a5" />
      {/* faded sides and short crew cut */}
      <path d="M17.6 27c-.4-6 2-11 6-13.5L40.5 13.5c4 2.5 6.4 7.5 6 13.5-1.4-3-2.6-4.6-3.6-5.2H21.2c-1 .6-2.2 2.2-3.6 5.2z" fill="#d6ad8a" />
      <path d="M19 21c1-7 6.5-10.5 13-10.5S44 14 45 21L43 18.6 41 19.8 39 18 37 19.4 35 17.8 33 19.2 31 17.8 29 19.4 27 18 25 19.6 23 18.4 21 19.8z" fill="#a57c52" />
      <path d="M24 14.5l1.5 2M29 12.5l.8 2.2M34.5 12.4l-.5 2.2M39.5 14l-1.2 2" stroke="#c49a6c" strokeWidth=".9" strokeLinecap="round" />
      {/* eyebrows, eyes, cheeks, smile */}
      <path d="M23.5 23.2q3-1.4 5.6 0M34.9 23.2q2.6-1.4 5.6 0" stroke="#8a6440" strokeWidth="1.3" fill="none" strokeLinecap="round" />
      <ellipse cx="26.5" cy="27.5" rx="1.9" ry="1.6" fill="#3b2618" />
      <ellipse cx="37.5" cy="27.5" rx="1.9" ry="1.6" fill="#3b2618" />
      <circle cx="27.1" cy="26.9" r=".55" fill="#fff" />
      <circle cx="38.1" cy="26.9" r=".55" fill="#fff" />
      <ellipse cx="22.5" cy="33" rx="2.6" ry="1.5" fill="#f4a3a3" opacity=".6" />
      <ellipse cx="41.5" cy="33" rx="2.6" ry="1.5" fill="#f4a3a3" opacity=".6" />
      <path d="M27.5 35q4.5 3.2 9 0" stroke="#b85c5c" strokeWidth="1.5" fill="none" strokeLinecap="round" />
    </svg>
  );
}

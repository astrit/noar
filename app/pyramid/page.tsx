import type { Metadata } from "next";
import PyramidExplorer from "./PyramidExplorer";

export const metadata: Metadata = {
  title: "Noar's Pyramid Adventure",
  description: "Explore the Great Pyramid of Giza in 3D with Noar.",
};

export default function PyramidPage() {
  return <PyramidExplorer />;
}
